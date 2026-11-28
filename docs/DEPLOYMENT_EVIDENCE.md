# Live AWS Audit & Acceptance Evidence (2026-11-28)

## 1. Terraform State & Validation
- `terraform -chdir="infrastructure/terraform" state list`: **108** entries.
- `terraform -chdir="infrastructure/terraform" validate`: **Success! The configuration is valid.**

## 2. RDS & Secrets Manager (Live CLI Audit)
- `evershop-mysql-lab`: `Engine: mysql 8.4.13`, `Class: db.t4g.micro`, `Status: available`, `MultiAZ: false`, `Public: false`, `Enc: true`, `IAM: true`.
- `evershop-pg-lab`: `Engine: postgres 15.17`, `Class: db.t4g.micro`, `Status: available`, `MultiAZ: false`, `Public: false`, `Enc: true`, `IAM: false`.
- Secret `rds!db-fa2ec776-463e-4af5-98dc-5fd82cafa975`: `RotationEnabled: true`, `LastRotatedDate: 2026-11-28T12:23:41+05:30`, `NextRotationDate: 2026-12-06T05:29:59+05:30`.
- MySQL IAM smoke test (`evershop_app@%`): `TLS_AES_256_GCM_SHA384`, DML-only grants verified. Temporary smoke-test resources destroyed.

## 3. ECS, ECR & CI/CD (Live CLI Audit)
- ECS Service `evershop-aws-platform-service`: `Status: ACTIVE`, `Desired: 1`, `Running: 0`, `Controller: ECS`, `Strategy: ROLLING`.
- ECR `evershop-aws-platform-app`: `Mutability: IMMUTABLE`, `ScanOnPush: true`, `imageIds: []`.
- CodeBuild: `["evershop-aws-platform-build"]`.
- CodePipeline: `[]` | CodeConnections: `[]`.

## 4. S3 & Image Processing (Live CLI Audit & Tests)
- `evershop-aws-platform-product-images-861754177663`: PublicAccessBlock all `true`, Encryption `AES256`, Versioning `Enabled`, Lifecycle (`30d -> INTELLIGENT_TIERING`, `90d -> GLACIER`), Daily CSV Inventory.
- Presigned GET (`aws s3 presign`): `HTTP 200`. *(Presigned PUT not tested.)*
- Binary WebP (`evershop-aws-platform-image-processor`): `HTTP 200`, `ContentType: image/webp`, `132` bytes, `RIFF...WEBP`.
- Malware scanner: pattern-based quarantine tested (`infected-test.txt` -> `quarantine/`); **no genuine ClamAV engine or `.cvd` signatures present**.

## 5. ASG & Resilience (Live CLI Audit & Tests)
- ASG `evershop-aws-platform-ecs-asg`: `Min: 1, Max: 4, Desired: 1`, `OnDemandBaseCapacity: 1`, `OnDemandPercentageAboveBaseCapacity: 25`, `Overrides: [c7i-flex.large, m7i-flex.large]`, `LifecycleHook: warmup-and-db-migration (120s)`.
- Live instance `i-01a31a173f739436a` (`c7i-flex.large`, `ap-south-1b`, `InService`, `Healthy`) replaced `i-013fbdb3228baf69f` in **125s**. *(AZ evacuation not tested.)*

## 6. WAFv2, Route 53, ACM & CloudFront (Live CLI Audit & Tests)
- Regional WAFv2 `evershop-aws-platform-alb-waf`: rules `["aws-managed-common-owasp", "rate-limit-2000"]`. XSS payload blocked with `HTTP 403`; ALB root returned `HTTP 502` (no running ECS task).
- Route 53 `HostedZones: []` | ACM `CertificateSummaryList: []`.
- CloudFront `E23TTXI4T59SLF` (`d2jgr77l1nhmsi.cloudfront.net`): OAC `E26JWPSJCFG7S1`, Key Group `4b6d4de1-d88a-43a2-afe8-31fb2988aab6`, 2 CF Functions. Verified `200` OAC+HSTS, `403` direct S3, `403` `/.env`, `200` valid signed URL, `403` expired/unsigned. `CacheHitRate`: `Datapoints: []`.
