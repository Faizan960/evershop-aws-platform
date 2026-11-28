# Task Compliance Matrix

## Overall Status Key
- ✅ PASS — Fully implemented and verified
- ⚙️ INFRASTRUCTURE PASS — AWS infra ready; application layer incomplete
- ⚠️ NEEDS CORRECTION — Implementation exists but has gaps
- ⏳ PENDING APPROVAL — Requires explicit human approval before action
- ❌ UNSUPPORTED — AWS Free account plan or service restriction; documented alternative provided
- 🔲 NOT YET APPLIED — Terraform code complete; not deployed

---

## Task 1 — Secure RDS Deployment with IAM and Rotation

| Acceptance Criterion | Status | Evidence / Notes |
|---|---|---|
| Private database networking (isolated subnets, no public access) | ✅ PASS | `PubliclyAccessible=false`; isolated DB subnets `subnet-05abca1518e09e70e`, `subnet-044edaa6dca146e4c` |
| MySQL 8.4.13 engine, `db.t4g.micro` | ✅ PASS | `evershop-mysql-lab`, `db-WIL4KHOCGGKUQS427WZISCQPXY` |
| TLS enforcement (`require_secure_transport=1`) | ✅ PASS | Parameter group `evershop-aws-platform-mysql84` applied |
| IAM database authentication enabled | ✅ PASS | `IAMDatabaseAuthenticationEnabled=true` confirmed via CLI |
| Secrets Manager automatic rotation (7-day) | ✅ PASS | Rotation verified; secret ARN: `rds!db-fa2ec776-463e-4af5-98dc-5fd82cafa975-RTCBUj` |
| PITR configured and validated | ✅ PASS | Recovery-point freshness: 4.25 min; restore test completed |
| `evershop-aws-platform-rds-connect` IAM policy | ✅ PASS | Scoped to `evershop_app` on exact resource ID |
| `evershop_app` user (DML-only, IAM auth, TLS) | 🔲 NOT YET APPLIED | `init-rds-app-user.sql` written; bootstrap Lambda ready; Stage 1 not applied |
| `evershop_migrator` user (DDL+DML, IAM auth, TLS) | 🔲 NOT YET APPLIED | Same as above |
| ECS task role with rds-db:connect permission | 🔲 NOT YET APPLIED | `modules/database_iam` Terraform ready; Stage 1 not applied |
| Multi-AZ RDS | ❌ UNSUPPORTED | Free account plan restriction; Single-AZ deployed; documented |

---

## Task 2 — Immutable ECS Deployment with ECR and CI/CD

| Acceptance Criterion | Status | Evidence / Notes |
|---|---|---|
| ECR repository with immutable tags and scan-on-push | 🔲 NOT YET APPLIED | `modules/ecr_ecs/main.tf`; `IMAGE_TAG_MUTABILITY=IMMUTABLE` |
| ECS cluster (EC2 launch capacity) | 🔲 NOT YET APPLIED | `modules/ecr_ecs/main.tf`; EC2 ASG in `modules/autoscaling` |
| Application Load Balancer | 🔲 NOT YET APPLIED | `modules/alb/main.tf`; blue/green target groups |
| Health checks (`/health` path, 200 matcher) | ⚠️ NEEDS CORRECTION | Health path exists in stub; real EverShop must expose `/health` |
| SSM Parameter Store configuration | 🔲 NOT YET APPLIED | `modules/database_iam` creates `/db/host`, `/db/name`, `/db/user` |
| CodeBuild build + unit test | 🔲 NOT YET APPLIED | `ci-cd/buildspec.yml` written; `npm test` passes on stub |
| CodeDeploy blue/green strategy | 🔲 NOT YET APPLIED | `modules/cicd/main.tf`; CodeDeploy ECS deployment group |
| CodePipeline automated trigger | ⚠️ NEEDS CORRECTION / USER INPUT | `aws_codepipeline.app` **exists** in `modules/cicd/main.tf` with `count = var.codestar_connection_arn != "" ? 1 : 0`. Not in saved Stage 2 review plan (stale); requires GitHub CodeConnections OAuth authorization in AWS Console. |
| Immutable image tagging (commit SHA) | 🔲 NOT YET APPLIED | `buildspec.yml` uses `$CODEBUILD_RESOLVED_SOURCE_VERSION` |
| Rollback on failure | 🔲 NOT YET APPLIED | `auto_rollback_configuration.enabled=true` in CodeDeploy |
| Actual EverShop commerce application | ⚠️ NEEDS CORRECTION | Health-check stub only; `@evershop/evershop` requires PostgreSQL |
| PostgreSQL RDS for EverShop app | ⏳ PENDING APPROVAL | Required for real app; ~\$15/mo; not provisioned |

---

## Task 3 — Advanced S3 Product Image Storage

| Acceptance Criterion | Status | Evidence / Notes |
|---|---|---|
| Private S3 product-image bucket (BucketOwnerEnforced, public access blocked) | 🔲 NOT YET APPLIED | `modules/s3_images/main.tf` |
| SSE-S3 encryption | 🔲 NOT YET APPLIED | `modules/s3_images/main.tf` |
| Object versioning | 🔲 NOT YET APPLIED | `modules/s3_images/main.tf` |
| Intelligent-Tiering lifecycle (day 30) → Glacier Flexible Retrieval (day 90) | 🔲 NOT YET APPLIED | `modules/s3_images/main.tf` |
| S3 Inventory (Daily, CSV) | 🔲 NOT YET APPLIED | `modules/s3_images/main.tf` |
| S3 event notification → Lambda malware scanner | 🔲 NOT YET APPLIED | `modules/s3_images/main.tf` |
| Lambda malware scanner (ClamAV stub + quarantine) | 🔲 NOT YET APPLIED | `lambda/malware-scanner/handler.py` |
| Pre-signed upload and download URLs | ⚠️ NEEDS CORRECTION | URL generation logic not yet written (needs EverShop app integration) |
| S3 Object Lambda (WebP / thumbnail) | ❌ UNSUPPORTED | Unavailable for new customers; regional Lambda + Function URL substitute implemented |
| Glacier Deep Archive | ❌ Not used | Lifecycle ends at Glacier Flexible Retrieval (Free-plan appropriate) |

---

## Task 4 — Auto Scaling with Mixed Instances and Resilience Testing

| Acceptance Criterion | Status | Evidence / Notes |
|---|---|---|
| EC2 ASG with mixed On-Demand + Spot | 🔲 NOT YET APPLIED | `modules/autoscaling/main.tf`; `t3.medium` (2 vCPU, 4 GiB On-Demand base) + `t3.small` (2 vCPU, 2 GiB Spot fallback). `t3.micro`/`t3a.micro` removed (below EverShop 2 vCPU / 2 GB minimum). |
| Launch template (IMDSv2 required, ECS-optimized AMI, x86_64) | 🔲 NOT YET APPLIED | `modules/autoscaling/main.tf`; `t4g.micro` (ARM64) excluded; `ECS_RESERVED_MEMORY=256` configured |
| Lifecycle hooks (warm-up / DB migration guard) | 🔲 NOT YET APPLIED | `modules/autoscaling/main.tf`; 120s heartbeat |
| CPU target tracking policy (60%) | 🔲 NOT YET APPLIED | `modules/autoscaling/main.tf` |
| ALB request count target tracking (100 req/target) | 🔲 NOT YET APPLIED | `modules/autoscaling/main.tf` |
| Health-check replacement | 🔲 NOT YET APPLIED | ASG `health_check_type=EC2`; ECS handles task placement |
| Controlled instance termination test | 🔲 NOT YET APPLIED | `scripts/resilience-test.ps1` written; dry-run mode |
| AZ evacuation test | 🔲 NOT YET APPLIED | `scripts/resilience-test.ps1` written; dry-run mode |
| AWS FIS chaos engineering | ❌ UNSUPPORTED | Unavailable on Free plan; manual script substitute documented |

---

## Task 5 — Route 53, ACM, WAF and HTTPS

| Acceptance Criterion | Status | Evidence / Notes |
|---|---|---|
| Regional AWS WAFv2 (ALB) — OWASP common rules + rate limit 2000 req/IP | 🔲 NOT YET APPLIED | `modules/dns_waf/main.tf` |
| WAF-ALB association | 🔲 NOT YET APPLIED | `modules/dns_waf/main.tf` |
| Static maintenance website (S3 bucket + website config) | 🔲 NOT YET APPLIED | `modules/dns_waf/main.tf` |
| Route 53 hosted zone | ⏳ PENDING APPROVAL / USER INPUT | Requires registered domain name (`domain_name` variable is `""`) |
| ACM certificate (ALB, `ap-south-1`) | ⏳ PENDING APPROVAL / USER INPUT | Requires domain name (`domain_name != ""`); regional `ap-south-1` cert only; DNS validation required |
| CloudFront custom domain & `us-east-1` ACM | ⏳ PENDING APPROVAL / USER INPUT | Currently uses `cloudfront_default_certificate = true` (`*.cloudfront.net`); custom domain requires `us-east-1` ACM cert (cross-region) and domain delegation |
| HTTP-to-HTTPS redirect + HSTS headers | ⏳ PENDING APPROVAL | Depends on ACM cert + HTTPS listener (ALB) |
| CloudFront WAF | ⚠️ NOT CLAIMED | CloudFront WAF eligibility unconfirmed on Free account plan; Regional WAFv2 on ALB is implemented |
| DNS failover configuration | ⏳ PENDING APPROVAL | Requires Route 53 zone |

---

## Task 6 — CloudFront with OAC, Signed URLs and Edge Enhancements

| Acceptance Criterion | Status | Evidence / Notes |
|---|---|---|
| CloudFront distribution (private S3 origin via OAC) | 🔲 NOT YET APPLIED | `modules/cloudfront/main.tf` |
| S3 Origin Access Control | 🔲 NOT YET APPLIED | `modules/cloudfront/main.tf` |
| Cache policies (TTL 1 day / 1 year, query string filter: `w`, `format`) | 🔲 NOT YET APPLIED | `modules/cloudfront/main.tf` |
| CloudFront Functions (viewer-request malicious filtering + viewer-response HSTS/cache headers) | 🔲 NOT YET APPLIED | `lambda/edge-functions/viewer-request.js`, `viewer-response.js` |
| Signed URLs for private assets | ⚠️ NEEDS CORRECTION | CloudFront key group / trusted key pairs not yet implemented |
| Cache hit-ratio reporting | 🔲 NOT YET APPLIED | `scripts/cloudfront-metrics.ps1` written |
| Lambda@Edge | ❌ UNSUPPORTED | Unavailable on Free account plan; CloudFront Functions substitute documented |

---

## Free Plan Restriction Summary

| Restriction | Assignment Requirement | Status | Alternative |
|---|---|---|---|
| Multi-AZ RDS | Task 1 | ❌ UNSUPPORTED | Single-AZ; documented |
| S3 Object Lambda | Task 3 | ❌ UNSUPPORTED | Regional Lambda + Function URL |
| AWS Fault Injection Service | Task 4 | ❌ UNSUPPORTED | Manual resilience-test.ps1 |
| Lambda@Edge | Task 6 | ❌ UNSUPPORTED | CloudFront Functions |
