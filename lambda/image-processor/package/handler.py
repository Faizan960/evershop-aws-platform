import base64
import io
import json
import os
import urllib.parse

import boto3
from PIL import Image

s3 = boto3.client("s3")
IMAGES_BUCKET = os.environ["IMAGES_BUCKET"]


def lambda_handler(event, context):
    """Regional Lambda endpoint substituting S3 Object Lambda for binary WebP & thumbnail delivery."""
    params = event.get("queryStringParameters") or {}
    key = params.get("key")
    fmt = (params.get("format") or "webp").upper()
    if fmt == "WEBP":
        content_type = "image/webp"
    elif fmt in ("JPEG", "JPG"):
        fmt = "JPEG"
        content_type = "image/jpeg"
    else:
        fmt = "PNG"
        content_type = "image/png"

    try:
        width = max(16, min(2048, int(params.get("width", "400"))))
    except ValueError:
        width = 400

    if not key:
        return {
            "statusCode": 400,
            "headers": {"Content-Type": "application/json"},
            "body": json.dumps({"error": "Missing 'key' query parameter"}),
        }

    safe_key = urllib.parse.unquote_plus(key).lstrip("/")
    obj = s3.get_object(Bucket=IMAGES_BUCKET, Key=safe_key)
    raw_bytes = obj["Body"].read()

    with Image.open(io.BytesIO(raw_bytes)) as img:
        if img.mode in ("RGBA", "P") and fmt == "JPEG":
            img = img.convert("RGB")
        ratio = width / float(img.width)
        height = max(1, int(img.height * ratio))
        resized = img.resize((width, height), Image.Resampling.LANCZOS)
        out = io.BytesIO()
        resized.save(out, format=fmt, quality=82)
        encoded = base64.b64encode(out.getvalue()).decode("ascii")

    return {
        "statusCode": 200,
        "headers": {
            "Content-Type": content_type,
            "Cache-Control": "public, max-age=86400",
        },
        "isBase64Encoded": True,
        "body": encoded,
    }
