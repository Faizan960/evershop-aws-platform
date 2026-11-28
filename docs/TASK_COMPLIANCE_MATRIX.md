# Task Compliance Matrix (Reconciled Against Live AWS State)

## Status Key
- **PASS** — Implemented and supported by live evidence.
- **PARTIAL** — Implemented, but an acceptance criterion remains unverified or incomplete.
- **PENDING USER INPUT** — Requires an external input (GitHub OAuth or registered domain).
- **UNSUPPORTED** — Not available under the current AWS Free Account Plan.
- **NOT IMPLEMENTED** — Not deployed or not functional.

---

## Task 1 — Secure MySQL RDS
| Requirement | Status | Live Evidence / Notes |
| :--- | :--- | :--- |
| Private RDS, encryption, TLS, IAM auth, 7-day rotation, PITR | **PASS** | `evershop-mysql-lab` (`8.4.13`, `available`), `LastRotatedDate: 2026-11-28T12:23:41+05:30` |
| `evershop_app` (DML) & `evershop_migrator` (DDL+DML) + IAM smoke test | **PASS** | `evershop_app@%` verified over `TLS_AES_256_GCM_SHA384`; temp smoke-test destroyed |
| Multi-AZ RDS | **UNSUPPORTED** | Free Account Plan restriction (`MultiAZ: false`) |

## Task 2 — Official EverShop + PostgreSQL + ECS + ALB + CI/CD
| Requirement | Status | Live Evidence / Notes |
| :--- | :--- | :--- |
| PostgreSQL 15 RDS (`evershop-pg-lab`) | **PASS** | `postgres 15.17`, `db.t4g.micro`, `available`, `Enc: true`, `Public: false` |
| ALB, Target Groups, ECR (immutable + scan), ECS Cluster, CodeBuild | **PASS** | ALB active, ECR `IMMUTABLE` + `ScanOnPush: true`, ECS cluster active, CodeBuild exists |
| ECS Deployment Strategy | **PARTIAL** | Live service uses `Controller: ECS`, `Strategy: ROLLING` (**not** Blue/Green) |
| CodeDeploy Blue/Green | **UNSUPPORTED** | `SubscriptionRequiredException` on Free Account Plan |
| CodePipeline + GitHub Source | **PENDING USER INPUT** | `list-pipelines: []`, `list-connections: []` — awaiting Console OAuth ARN |
| Official EverShop Container & Storefront | **NOT IMPLEMENTED** | ECR `imageIds: []`, ECS `Running: 0`, ALB returns `HTTP 502` |

## Task 3 — Advanced S3 Product Image Storage
| Requirement | Status | Live Evidence / Notes |
| :--- | :--- | :--- |
| Private S3, BucketOwnerEnforced, AES256, Versioning, Lifecycle, Inventory | **PASS** | Verified via `s3api` (`30d->INTELLIGENT_TIERING`, `90d->GLACIER`, Daily CSV) |
| Binary WebP Transformation (Regional Lambda) | **PASS** | `Pillow 12.2.0` returned `HTTP 200`, `image/webp`, `RIFF...WEBP` |
| Pre-signed URLs | **PARTIAL** | Presigned GET verified (`HTTP 200`); presigned PUT **not** tested |
| Malware Scanning (ClamAV) | **PARTIAL** | Pattern-based quarantine tested; **no genuine ClamAV engine or `.cvd` signatures** |
| S3 Object Lambda | **UNSUPPORTED** | Unavailable for new customers; replaced by regional Lambda Function URL |

## Task 4 — Mixed Auto Scaling & Resilience
| Requirement | Status | Live Evidence / Notes |
| :--- | :--- | :--- |
| Mixed ASG (`c7i-flex.large` + `m7i-flex.large` Spot), IMDSv2, Lifecycle Hook, Scaling | **PASS** | Live ASG `InService` (`c7i-flex.large`), `120s` hook, CPU + ALB request policies |
| Controlled Instance Termination & Replacement | **PASS** | `i-01a31a173f739436a` replaced `i-013fbdb3228baf69f` in `125s` |
| AZ Evacuation Test | **NOT IMPLEMENTED** | Not executed; RDS is Single-AZ |
| AWS Fault Injection Service (FIS) | **UNSUPPORTED** | Unavailable on Free Account Plan |

## Task 5 — Route 53, ACM, WAF & HTTPS
| Requirement | Status | Live Evidence / Notes |
| :--- | :--- | :--- |
| Regional WAFv2 on ALB + Maintenance S3 Site | **PASS** | `aws-managed-common-owasp` + `rate-limit-2000`; XSS blocked with `HTTP 403` |
| CloudFront HTTPS + HSTS | **PASS** | `Strict-Transport-Security: max-age=31536000; includeSubDomains` |
| Route 53 Hosted Zone, DNS Failover, ALB ACM Cert | **PENDING USER INPUT** | `HostedZones: []`, `CertificateSummaryList: []` — awaiting domain |
| Cross-Region `us-east-1` CloudFront ACM / WAF | **UNSUPPORTED** | Excluded on Free Account Plan |

## Task 6 — CloudFront, OAC, Signed URLs & Edge Functions
| Requirement | Status | Live Evidence / Notes |
| :--- | :--- | :--- |
| CloudFront OAC, Direct S3 Blocked, CF Functions, Signed URLs | **PASS** | `200` OAC, `403` direct S3, `403` `/.env`, `200` valid signed, `403` expired/unsigned |
| Cache Hit-Ratio Measurement | **PARTIAL** | Metric queried; returned `Datapoints: []` (insufficient traffic) |
| Lambda@Edge | **UNSUPPORTED** | Unavailable on Free Account Plan |
