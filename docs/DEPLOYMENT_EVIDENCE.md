# Deployment & Acceptance Test Evidence (2026-11-28)

## 1. Cost & Free Account Verification
- `aws ce get-cost-and-usage` (2026-11-01 to 2026-11-29): `NetUnblendedCost: 0 USD`, `UnblendedCost: 0 USD`.

## 2. Task 1 — MySQL IAM Smoke Test
- `evershop-aws-platform-rds-iam-smoke-test` invoked once (`StatusCode: 200`):
  - `current_user`: `evershop_app@%`
  - `version`: `8.4.13`
  - `ssl_cipher`: `TLS_AES_256_GCM_SHA384`
  - `grants`: `GRANT SELECT, INSERT, UPDATE, DELETE ON evershop.* TO evershop_app@%`
- Temporary `module.rds_smoke_test` (4 resources) destroyed immediately afterward.

## 3. Task 2 — PostgreSQL 15 RDS & ECS/ALB
- `evershop-pg-lab` (`db-FRLTMBADYTSUSD3UQP4L7GPPE4`): PostgreSQL `15.17`, `db.t4g.micro`, `sg-007860f77bcfeae7b`.
- `evershop-aws-platform-alb` (`28c55d39ab178d06`) + `evershop-aws-platform-cluster` (`1` `c7i-flex.large` `InService` node `i-013fbdb3228baf69f`).

## 4. Task 3 — S3 Malware Quarantine & Image Processor
- `clean-test.txt` uploaded -> tagged `scan-status=clean`.
- `infected-test.txt` uploaded -> quarantined to `s3://evershop-aws-platform-quarantine-861754177663/quarantine/infected-test.txt`.
- Image processor Function URL -> HTTP 200 JSON (`{"format":"webp","width":"400",...}`).

## 5. Task 6 — CloudFront OAC, HSTS, Edge Filtering & Signed URLs
- `https://d2jgr77l1nhmsi.cloudfront.net/clean-test.txt` -> **HTTP 200**, `Strict-Transport-Security: max-age=31536000; includeSubDomains`.
- Direct S3 `https://evershop-aws-platform-product-images-861754177663.s3.ap-south-1.amazonaws.com/clean-test.txt` -> **HTTP 403**.
- `https://d2jgr77l1nhmsi.cloudfront.net/.env` -> **HTTP 403**.
- `https://d2jgr77l1nhmsi.cloudfront.net/private/secret.txt` (unsigned) -> **HTTP 403**.
- `https://d2jgr77l1nhmsi.cloudfront.net/private/secret.txt` (valid signed URL, Key Pair `K18TTTI4MP1D24`) -> **HTTP 200**.
- `https://d2jgr77l1nhmsi.cloudfront.net/private/secret.txt` (expired signed URL) -> **HTTP 403**.
- All temporary S3 test objects deleted after verification.
