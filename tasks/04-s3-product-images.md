# Task 4 — S3 product images

Keep the bucket private. Enable Bucket owner enforced, Block Public Access, default encryption and versioning where appropriate. Use presigned URLs for controlled uploads/downloads. Serve public assets through CloudFront with Origin Access Control (OAC), not a public bucket.

Add lifecycle transitions to Intelligent-Tiering/Glacier based on access and retention requirements, configure S3 Inventory, and scan uploads through a quarantine prefix/queue plus Lambda container or ECS ClamAV worker. Test malware workflow only with the EICAR test file in an isolated test bucket.

S3 Object Lambda is unavailable to new customers; use a supported image-processing origin/service behind CloudFront for WebP/thumbnail transforms.
