# Task Compliance Matrix (Final Sprint State)

## Status Key
- **PASS** — Implemented and supported by live evidence.
- **PARTIAL** — Implemented, but an acceptance criterion remains unverified or incomplete.
- **PENDING USER INPUT** — Requires an external input (GitHub OAuth or registered domain).
- **UNSUPPORTED** — Not available under the current AWS Free Account Plan.
- **NOT IMPLEMENTED** — Not deployed or not functional.

---

## Task 1 — Secure MySQL RDS
| Requirement | Status | Live Evidence |
| :--- | :--- | :--- |
| Private RDS, encryption, TLS, IAM auth, 7-day rotation, PITR | **PASS** | `evershop-mysql-lab` (`8.4.13`, `available`), `LastRotatedDate: 2026-11-28T12:23:41+05:30` |
| `evershop_app` & `evershop_migrator` + live IAM smoke test | **PASS** | `evershop_app@%` verified over `TLS_AES_256_GCM_SHA384` |
| Multi-AZ RDS | **UNSUPPORTED** | Free Account Plan restriction (`MultiAZ: false`) |

## Task 2 — Official EverShop + PostgreSQL + ECS + ALB + CI/CD
| Requirement | Status | Live Evidence |
| :--- | :--- | :--- |
| PostgreSQL 15 RDS (`evershop-pg-lab`) | **PASS** | `postgres 15.17`, `db.t4g.micro`, `available`, `Enc: true`, `rds.force_ssl=1` |
| Official `@evershop/evershop` 2.4.0 Build & ECR Push (Immutable SHA) | **PASS** | CodeBuild `bdb8537` `SUCCEEDED`; ECR `IMMUTABLE` + `ScanOnPush: true` |
| Live EverShop Storefront, Catalogue, Search, Checkout & Admin | **PASS** | `15` seeded products, `8/8` images loaded via CloudFront OAC, all storefront/admin routes `HTTP 200` |
| Add to Cart (variant selection, cart persistence, badge) | **PASS** | `EVERSHOP_HOME_URL` fix (rev 7); Playwright: variant click `?color=1`, API call 200, cart 1 item, persists on reload, nav badge `"1"` |
| Native ECS `BLUE_GREEN` Deployment | **PASS** | `Controller: ECS`, `Strategy: BLUE_GREEN`, Rule `100` shifted `tg-green: Weight 100`; rev 7 deployed via `update-service` |
| CodeDeploy Blue/Green | **UNSUPPORTED** | `SubscriptionRequiredException` on Free Account Plan |
| CodePipeline Automated GitHub Trigger | **PENDING USER INPUT** | `list-connections: []` — awaiting Console OAuth ARN |

## Task 3 — Advanced S3 Product Image Storage
| Requirement | Status | Live Evidence |
| :--- | :--- | :--- |
| Private S3, BucketOwnerEnforced, AES256, Versioning, Lifecycle, Inventory | **PASS** | Verified via `s3api` |
| Pre-signed Upload (PUT) & Download (GET) URLs | **PASS** | Presigned PUT `HTTP 200` (`AES256`) & Presigned GET `HTTP 200` |
| Binary WebP Transformation (Regional Lambda) | **PASS** | `Pillow 12.2.0` -> `HTTP 200`, `image/webp`, `RIFF...WEBP` |
| Malware Scanning (ClamAV) | **PARTIAL** | Pattern-based quarantine tested; genuine ClamAV engine + `.cvd` requires Container Image |
| S3 Object Lambda | **UNSUPPORTED** | Replaced by regional Lambda Function URL |

## Task 4 — Mixed Auto Scaling & Resilience
| Requirement | Status | Live Evidence |
| :--- | :--- | :--- |
| Mixed ASG (`c7i-flex.large` + `m7i-flex.large` Spot), IMDSv2, Lifecycle Hook, Scaling | **PASS** | Live ASG `InService` (`c7i-flex.large`), `120s` hook, CPU + ALB request policies |
| Controlled Instance Termination & Replacement | **PASS** | Replaced in `125s` |
| Controlled AZ Evacuation (`ap-south-1b` -> `ap-south-1a`) | **PASS** | `i-08584d0b7a7d1baf5` (`ap-south-1a`) healthy & registered in ECS; 2-AZ restored |
| AWS Fault Injection Service (FIS) | **UNSUPPORTED** | Unavailable on Free Account Plan |

## Task 5 — Route 53, ACM, WAF & HTTPS
| Requirement | Status | Live Evidence |
| :--- | :--- | :--- |
| Regional WAFv2 on ALB + Maintenance S3 Site | **PASS** | XSS blocked with `HTTP 403` |
| CloudFront HTTPS + HSTS | **PASS** | `Strict-Transport-Security: max-age=31536000; includeSubDomains` |
| Route 53 Hosted Zone, DNS Failover, ALB ACM Cert | **PENDING USER INPUT** | `HostedZones: []`, `CertificateSummaryList: []` — awaiting domain |
| Cross-Region `us-east-1` CloudFront ACM / WAF | **UNSUPPORTED** | Excluded on Free Account Plan |

## Task 6 — CloudFront, OAC, Signed URLs & Edge Functions
| Requirement | Status | Live Evidence |
| :--- | :--- | :--- |
| CloudFront OAC, Direct S3 Blocked, CF Functions, Signed URLs | **PASS** | `200` OAC, `403` direct S3, `403` `/.env`, `200` valid signed, `403` expired/unsigned |
| Cache Hit Behavior & CloudWatch Metrics | **PARTIAL** | `X-Cache: Hit from cloudfront` & `Requests` (`5`, `12`) verified; `CacheHitRate` `[]` |
| Lambda@Edge | **UNSUPPORTED** | Unavailable on Free Account Plan |
