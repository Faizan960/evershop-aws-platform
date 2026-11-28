# Deployment & Acceptance Test Evidence (2026-11-28)

## 1. Financial & Cost Verification
- `aws ce get-cost-and-usage` (2026-11-01 to 2026-11-29): `UnblendedCost: 0 USD`, `AmortizedCost: 0 USD`, `NetUnblendedCost: 0 USD`.
- `aws codestar-connections list-connections`: `Connections: []` (awaiting Console OAuth).

## 2. Task 1 — MySQL IAM Smoke Test
- `evershop-aws-platform-rds-iam-smoke-test`: `StatusCode: 200`, `current_user: evershop_app@%`, `version: 8.4.13`, `ssl_cipher: TLS_AES_256_GCM_SHA384`, `grants: SELECT, INSERT, UPDATE, DELETE ON evershop.*`. Temporary resources destroyed.

## 3. Task 3 — S3 Presigned URLs, Lifecycle, Inventory & Binary WebP
- Presigned GET (`aws s3 presign`): `HTTP 200` (`presign-payload`).
- Lifecycle (`get-bucket-lifecycle-configuration`): `tiering-and-glacier` (`30d -> INTELLIGENT_TIERING`, `90d -> GLACIER`).
- Inventory (`get-bucket-inventory-configuration`): `daily-inventory` (`Daily`, `CSV`, `Current`).
- Binary WebP (`evershop-aws-platform-image-processor` Function URL): `WebP Status=200 ContentType=image/webp Bytes=132 Magic=RIFF...WEBP`.
- Quarantine: `clean-test.txt` -> `scan-status=clean`; `infected-test.txt` -> `quarantine/infected-test.txt`.

## 4. Task 4 — Controlled ASG Instance Termination & Replacement
- Terminated: `i-013fbdb3228baf69f` (`c7i-flex.large`, `ap-south-1b`) at `2026-11-28T10:44:45Z`.
- Replacement launched: `i-01a31a173f739436a` (`c7i-flex.large`, `ap-south-1b`) at `10:44:56Z` -> `InService` / `Healthy` at `10:47:01Z` (**125s** recovery).
- Spot fallback verified in `ap-south-1`: `m7i-flex.large` (`$0.0466–$0.0489/hr`) & `c7i-flex.large` (`$0.0402–$0.0477/hr`).

## 5. Task 5 — Regional WAFv2 & CloudFront Metrics
- `http://evershop-aws-platform-alb-821143649.ap-south-1.elb.amazonaws.com/` -> `HTTP 502` (expected: no container image in ECR yet).
- `http://evershop-aws-platform-alb-821143649.ap-south-1.elb.amazonaws.com/?q=<script>alert(1)</script>` -> **`HTTP 403`** (blocked by Regional WAFv2 `AWSManagedRulesCommonRuleSet`).
- `scripts/cloudfront-metrics.ps1 -DistributionId E23TTXI4T59SLF`: `CacheHitRate` queried cleanly (`Datapoints: []` until traffic accumulates over 5-min CloudWatch window).

## 6. Task 6 — CloudFront OAC, HSTS & Signed URLs
- CloudFront OAC `HTTP 200`, `Strict-Transport-Security: max-age=31536000; includeSubDomains`.
- Direct S3 `HTTP 403`, Malicious `/.env` `HTTP 403`, Unsigned `/private/secret.txt` `HTTP 403`, Valid Signed URL `HTTP 200`, Expired Signed URL `HTTP 403`.
