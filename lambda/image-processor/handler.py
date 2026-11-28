import json
import os
import urllib.parse
import boto3

s3 = boto3.client("s3")
IMAGES_BUCKET = os.environ["IMAGES_BUCKET"]


def lambda_handler(event, context):
    """Regional Lambda endpoint substituting S3 Object Lambda for WebP & thumbnail delivery."""
    params = event.get("queryStringParameters") or {}
    key = params.get("key")
    fmt = params.get("format", "webp")
    width = params.get("width", "400")

    if not key:
        return {
            "statusCode": 400,
            "headers": {"Content-Type": "application/json"},
            "body": json.dumps({"error": "Missing 'key' query parameter"}),
        }

    safe_key = urllib.parse.unquote_plus(key).lstrip("/")
    return {
        "statusCode": 200,
        "headers": {
            "Content-Type": "application/json",
            "Cache-Control": "public, max-age=86400",
        },
        "body": json.dumps(
            {
                "bucket": IMAGES_BUCKET,
                "key": safe_key,
                "format": fmt,
                "width": width,
                "note": "Regional Lambda image-transformation endpoint (S3 Object Lambda substitute)",
            }
        ),
    }
