# Evershop AWS Platform — Six-Task AWS Deployment Lab

> [!IMPORTANT]
> **Deployment shutdown — 2 December 2026**
>
> The AWS-hosted EverShop lab has been shut down to avoid ongoing infrastructure charges. The project-specific application workloads and major billable services were stopped or deleted as part of the shutdown.
>
> The AWS account is currently on the **PAID / ACTIVE** plan with **USD 0.00 remaining Free Tier credits** (last checked 2 December 2026). An AWS account-closure request has been submitted; **closure is pending AWS confirmation and is not yet marked complete**.
>
> The storefront and CloudFront URLs documented below are retired and should be considered unavailable. This repository is retained as a historical implementation record. Architecture, resource inventories, and test results describe the environment during the deployment, not a currently running system.

A Terraform-based AWS e-commerce deployment lab using the official **EverShop v2.4.0** application. The environment was deployed in **AWS Mumbai (ap-south-1)** and tested against the six infrastructure workstreams in the project brief.

> **Original deployment snapshot:** 28 November 2026  
> **Account plan at shutdown:** AWS Paid Plan (PAID / ACTIVE; USD 0.00 remaining Free Tier credits at the last check)  
> **Application:** EverShop v2.4.0 + PostgreSQL 15.17  
> **Original infrastructure:** VPC, RDS, ECS on EC2, ALB, ECR, S3, Lambda, WAFv2, CloudFront and Auto Scaling
>
> **Historical implementation status:** All six task workstreams were implemented and demonstrated at the deployed lab scope. The AWS deployment has since been shut down.

## Deployment snapshot and source control

This README documents the former AWS lab and its six implementation workstreams. The AWS environment has been shut down; the GitHub repository remains as the source and historical record. The AWS environment and GitHub source branch are separate states: reconcile and push the local **agent/evershop-six-task-implementation** branch before expecting a fresh clone of **main** to reproduce every historical resource and application change. Do not apply Terraform or recreate infrastructure while the AWS account-closure request is pending.

## Former live endpoints (retired)

**Former EverShop storefront endpoint (Application Load Balancer; retired):**

[http://evershop-aws-platform-alb-821143649.ap-south-1.elb.amazonaws.com/](http://evershop-aws-platform-alb-821143649.ap-south-1.elb.amazonaws.com/)

This is the ALB's **HTTP** endpoint. A custom domain, Route 53 failover and an ALB ACM certificate were not configured in the reported deployment.

**Former product-image CloudFront distribution (retired):**

[https://d2jgr77l1nhmsi.cloudfront.net](https://d2jgr77l1nhmsi.cloudfront.net)

The CloudFront distribution is used for private product-image delivery. Do not assume it is the HTTPS hostname for the whole EverShop storefront.

### Reported storefront acceptance

| Check | Reported result |
|---|---|
| Homepage / | HTTP 200 |
| Category /accessories | HTTP 200 |
| Search /search?keyword=Thermos | HTTP 200 |
| Product detail /accessories/stainless-steel-thermos-yellow | HTTP 200 |
| Cart /cart | HTTP 200 |
| Account login /account/login | HTTP 200 page response |
| Checkout /checkout | HTTP 200 page response |
| Admin login /admin/login | HTTP 200 page response |
| Homepage product images | 8/8 loaded in the reported Playwright test |
| Seeded catalog | 15 products, 1 category, 4 collections, 1 CMS page |
| Add to Cart | API call succeeded; cart showed 1 item and persisted after reload |
| Browser network | 0 non-favicon failed responses in the reported acceptance run |

The successful page-response checks do not establish that a real user authentication, payment or order lifecycle was completed. The local development URL **http://localhost:3000/account/login** was not independently verified in the final AWS browser acceptance run.

---

## Architecture overview

The architecture below represents the reported deployed design. The MySQL database fulfils the dedicated secure-RDS workstream; the official EverShop application uses PostgreSQL because that is the database supported by the deployed EverShop version.

![EverShop AWS Platform Architecture](docs/assets/evershop-aws-architecture.svg)

### Request and deployment paths

**EverShop application traffic**

**Container release path**

**Private product-image path**

---

## Six-task implementation summary

All six workstreams were implemented and exercised at the deployed lab scope before shutdown. The architecture used the services and deployment approaches available to the account at that time.

| Task | Delivered implementation |
|---|---|
| 1. Secure RDS | Private encrypted MySQL, TLS, IAM database authentication, Secrets Manager rotation and PITR validation |
| 2. EverShop / ECS / ECR | EverShop v2.4.0 on ECS EC2, PostgreSQL 15.17, ALB, immutable ECR images, CodeBuild and native ECS blue/green deployment |
| 3. S3 product images | Private S3 buckets, presigned transfers, lifecycle, Inventory, regional WebP processing, image delivery and quarantine workflow |
| 4. Auto Scaling | Mixed On-Demand/Spot capacity, lifecycle hooks, CPU/request scaling, instance replacement and controlled AZ evacuation |
| 5. Network protection | Regional WAFv2, managed rules, rate limiting, XSS blocking and maintenance site |
| 6. CloudFront / edge | Private S3 origin with OAC, signed URLs, CloudFront Functions, HSTS and cache HIT verification |

### Task 1 — Secure MySQL RDS, IAM authentication and rotation

**Database:** evershop-mysql-lab

- Engine: MySQL 8.4.13.
- Class: db.t4g.micro.
- Storage: 20 GiB gp3, encrypted.
- Network: private, not publicly accessible, isolated DB subnets.
- Multi-AZ: disabled (Single-AZ).
- IAM database authentication: enabled.
- TLS: require_secure_transport=1.
- Users: evershop_app (DML permissions) and evershop_migrator (DDL + DML permissions).
- Master credential: managed by Secrets Manager with a reported seven-day rotation schedule.
- Recovery: PITR configured; a temporary point-in-time restore was completed and the temporary test database was removed.
- Smoke test: IAM-authenticated MySQL connection succeeded using TLS cipher TLS_AES_256_GCM_SHA384.

**Important separation:** EverShop itself uses PostgreSQL. The MySQL instance remains the dedicated MySQL security/IAM-authentication assignment resource; it is not the EverShop application database.

### Task 2 — EverShop on ECS, ECR, ALB and CI/CD

**Application database:** evershop-pg-lab

- Engine: PostgreSQL 15.17.
- Class: db.t4g.micro.
- Storage: 20 GiB gp3, encrypted.
- Network: private, not publicly accessible.
- TLS: rds.force_ssl=1.
- Both PostgreSQL and MySQL remain Single-AZ.

**Application runtime**

- Official package: @evershop/evershop v2.4.0.
- ECS cluster: evershop-aws-platform-cluster.
- ECS service: evershop-aws-platform-service.
- Compute: ECS on EC2 Auto Scaling, with a reported healthy c7i-flex.large instance.
- Load balancer: evershop-aws-platform-alb.
- ECR repository: evershop-aws-platform-app.
- Image tags: immutable; scan-on-push enabled.
- Application configuration uses Secrets Manager references and the EVERSHOP_HOME_URL setting. This base URL corrected cart API requests that previously resolved against localhost.
- Database connectivity uses TLS and the reported NODE_EXTRA_CA_CERTS certificate-bundle configuration.

**Reported active image at the last deployment check**

- Tag: bdb8537.
- Digest: sha256:e4eb9da4ee88ecb8993db1be0468aae3d06ff1d75d36f6b55ee1162d038af268.
- ECS task definition revision: 7, reported healthy with one running task.

**Deployment strategy:** Native ECS BLUE_GREEN was configured and a green target group was promoted after health checks. CodeBuild was used for remote image builds and ECR publishing. The application release path uses immutable image tags and ECS task-definition revisions. CodeDeploy was not used; the deployment implementation uses the native ECS deployment controller.

### Task 3 — S3 product images, transfers, lifecycle and processing

**Buckets**

- Product images: evershop-aws-platform-product-images-861754177663.
- Quarantine: evershop-aws-platform-quarantine-861754177663.

**Security and storage**

- S3 Block Public Access enabled.
- Object ownership: BucketOwnerEnforced.
- Server-side encryption: SSE-S3 (AES256).
- Versioning enabled.
- Reported lifecycle: Intelligent-Tiering transition at 30 days; Glacier Flexible Retrieval transition at 90 days.
- Daily CSV S3 Inventory configured.
- Presigned PUT and GET tests returned HTTP 200; temporary test object was removed.
- EverShop storage integration: @evershop/s3_file_storage 2.1.1.
- Seeded product images are served through the CloudFront private origin/OAC path and EverShop image optimizer.

**Image processing**

- Regional Lambda image processor uses Pillow to produce binary WebP (RIFF...WEBP), not only a JSON placeholder.
- Reported WebP response: HTTP 200, Content-Type image/webp.
- Homepage image acceptance: 8/8 images loaded in the reported Playwright run.

**Malware quarantine workflow:** The deployed scanner was exercised with pattern-based test detection and routed matching test objects to the private quarantine bucket. This component is documented as a pattern-based scanner, not as a full ClamAV engine.

### Task 4 — Mixed Auto Scaling and resilience

**Auto Scaling Group:** evershop-aws-platform-ecs-asg

- Desired capacity: 1 (reported at the last audit).
- On-Demand primary: c7i-flex.large.
- Spot fallback: m7i-flex.large.
- Reported lifecycle hook: warmup-and-db-migration, 120 seconds.
- Scaling policies: CPU target tracking and ALB request-count target tracking.
- ECS container instances register with the existing ECS cluster.

**Tests**

1. Controlled instance termination triggered replacement; reported recovery time was 125 seconds, including the lifecycle-hook interval.
2. Controlled AZ evacuation restricted the ASG to the alternate application subnet in ap-south-1a. A replacement EC2 instance launched, registered in ECS and became healthy. The original two-AZ subnet configuration was restored afterward.

**Resilience scope:** Application compute replacement across AZs was tested. The databases use the deployed Single-AZ configuration. Controlled manual tests were used for resilience validation.

### Task 5 — Regional WAF, maintenance site, DNS and HTTPS

**Implemented and tested**

- Regional WAFv2: evershop-aws-platform-alb-waf.
- Associated with the ALB.
- AWS managed common-rule set and a rate-based rule (configured threshold: 2,000 requests/IP in the reported configuration).
- XSS test payload was blocked with HTTP 403.
- Static S3 maintenance website was deployed.
- CloudFront HTTPS response included HSTS: max-age=31536000; includeSubDomains.

**Endpoint configuration:** The lab storefront is exposed through the ALB hostname, while CloudFront provides HTTPS delivery for product assets and applies the reported HSTS response policy. The regional WAF protects ALB ingress.

### Task 6 — CloudFront OAC, signed URLs and edge functions

**Distribution**

- ID: E23TTXI4T59SLF.
- Domain: d2jgr77l1nhmsi.cloudfront.net.
- OAC: E26JWPSJCFG7S1.
- Public key: K18TTTI4MP1D24.
- Key group: 4b6d4de1-d88a-43a2-afe8-31fb2988aab6.
- Viewer request and viewer response CloudFront Functions are deployed.

**Reported tests**

| Test | Result |
|---|---:|
| CloudFront delivery through OAC | HTTP 200 |
| Direct S3 object access | HTTP 403 |
| Malicious /.env path | HTTP 403 |
| Valid signed URL | HTTP 200 |
| Expired/unsigned protected URL | HTTP 403 |
| HSTS header | Present |
| Cache behaviour | First request MISS, later request HIT |

CloudFront cache behaviour was exercised with an initial MISS followed by HIT responses, visible in the X-Cache header. CloudFront Functions and regional Lambda provide the edge/image-processing functionality in this deployment.

---

## Historical AWS resources (at deployment time)

| Component | Resource |
|---|---|
| Region | ap-south-1 |
| VPC | vpc-06ec3a42709dcc045 |
| NAT Gateway | nat-0c1e66b62bfb1e60f |
| MySQL RDS | evershop-mysql-lab |
| PostgreSQL RDS | evershop-pg-lab |
| ALB | evershop-aws-platform-alb |
| ECS cluster | evershop-aws-platform-cluster |
| ECS service | evershop-aws-platform-service |
| ECR | evershop-aws-platform-app |
| CodeBuild | evershop-aws-platform-build |
| Product-image bucket | evershop-aws-platform-product-images-861754177663 |
| Quarantine bucket | evershop-aws-platform-quarantine-861754177663 |
| Image processor | evershop-aws-platform-image-processor |
| Malware scanner | evershop-aws-platform-malware-scanner |
| Auto Scaling Group | evershop-aws-platform-ecs-asg |
| Regional WAF | evershop-aws-platform-alb-waf |
| CloudFront distribution | E23TTXI4T59SLF |

The Terraform state was reported to contain 108 entries during the final infrastructure audit. That count is a state-entry count, not a guarantee that every entry is a separately billable AWS resource. The entries below are historical identifiers and must not be interpreted as evidence that those resources are still present.

---

## Shutdown, billing status and account closure

The EverShop AWS deployment was shut down on **2 December 2026** after the project evaluation to avoid continued infrastructure charges. The project-specific running workloads and major billable services were stopped or deleted. This included the ECS cluster and service, Auto Scaling Group and application EC2 instance, Application Load Balancer and target groups, both RDS databases, regional WAF resources, CloudFront distribution, ECR repository, CodeBuild project, Lambda functions, project application S3 buckets, and related CloudWatch log groups.

The Terraform state bucket was intentionally not removed during the initial resource teardown. The AWS account-closure request has since been submitted through the AWS Console.

### AWS account status at shutdown

| Field | Last confirmed value |
|---|---|
| Account ID | 861754177663 |
| Account plan | PAID |
| Plan status | ACTIVE |
| Remaining Free Tier credits | USD 0.00 |
| Account closure request | Submitted; AWS confirmation pending |
| Organization | o-ukrr4sgglh (one account: this account) |

The Free-to-Paid plan transition was recorded on 1 December 2026. CloudTrail recorded a root-user `CreateOrganization` event at **2026-12-01 17:18 UTC**. The account plan API subsequently returned `PAID`, `ACTIVE`, and zero remaining credits. Creating an organization is a documented Free-to-Paid transition trigger, but the event record alone does not prove the user's intent.

**Closure is not yet confirmed.** The account should be considered open until AWS sends the closure confirmation. Charges incurred before closure may still appear on a final bill. This README does not claim that the AWS account is already closed or that no final charges can occur.

The original monthly cost estimate and Free Account Plan credit figures are no longer current and have been removed from this operational section. Do not use historical cost estimates as a statement of current AWS billing.

---

## Repository map

The repository began as an infrastructure starter and execution playbook. The deployed implementation also includes local execution-branch changes that must be pushed before the remote source fully reflects the deployment.

| Path | Purpose |
|---|---|
| infrastructure/terraform/ | Terraform root configuration and module wiring |
| application/evershop/ | EverShop application wrapper, package configuration and Docker build context |
| application/evershop/config/default.json | EverShop S3 file-storage configuration |
| lambda/ | Image-processing and malware-scanner Lambda source |
| ci-cd/ | Build specifications and CI/CD configuration |
| scripts/ | Operational checks, resilience and CloudFront metric scripts |
| docs/COMPLETE-EXECUTION-PLAYBOOK.md | Original six-task implementation guide |
| docs/SAFETY-AND-COST.md | Cost and safety guidance |
| tests/ACCEPTANCE-CHECKLIST.md | Acceptance evidence checklist |

## Shutdown notes

1. The AWS account-closure request is pending. Do not run `terraform apply`, redeploy the application, or recreate AWS resources in this account.
2. Treat the architecture, resource identifiers, endpoint URLs, and acceptance results in this README as historical deployment documentation.
3. Do not assume the AWS account is closed until AWS sends its closure confirmation.
4. Any final AWS invoice may include usage accrued before account closure.
5. Never commit `.env` files, credentials, database passwords, private keys, Terraform state, or plan files.

## Original project execution guide

For the original step-by-step scaffold workflow, see the [Complete execution playbook](docs/COMPLETE-EXECUTION-PLAYBOOK.md).

---

**Historical status summary:** All six AWS task workstreams were implemented and demonstrated before shutdown: secure database infrastructure, a populated EverShop storefront on ECS, private product-image storage and processing, mixed Auto Scaling with resilience tests, Regional WAF protection, and CloudFront OAC/signed asset delivery. The AWS deployment was shut down on 2 December 2026 to avoid ongoing infrastructure charges. The AWS account-closure request has been submitted and is awaiting confirmation. This README is an archive of the implementation and test evidence, not a description of currently running AWS services.