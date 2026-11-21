# Lambda@Edge

Create the function in us-east-1, publish a numbered version, then associate that version with the CloudFront behavior. Keep viewer-request logic small and deterministic. Do not put secrets in function code. Test query filtering, cache headers and signed URL behavior.
