# Evershop AWS Platform — Six-Task AWS Deployment Lab

A Terraform-based AWS e-commerce deployment lab using the official **EverShop v2.4.0** application. The environment was deployed in **AWS Mumbai (ap-south-1)** and tested against the six infrastructure workstreams in the project brief.

> **Deployment snapshot:** 28 November 2026  
> **Account plan:** AWS Free Account Plan (FREE / ACTIVE at the last check)  
> **Application:** EverShop v2.4.0 + PostgreSQL 15.17  
> **Infrastructure:** VPC, RDS, ECS on EC2, ALB, ECR, S3, Lambda, WAFv2, CloudFront and Auto Scaling
>
> **Implementation status:** All six task workstreams have been implemented and demonstrated at the deployed lab scope, using Free Account Plan-compatible alternatives where required.

## Deployment snapshot and source control

This README documents the deployed AWS lab and its six implementation workstreams. The AWS environment and the GitHub source branch are separate states: reconcile and push the local **agent/evershop-six-task-implementation** branch before expecting a fresh clone of **main** to reproduce every deployed resource and application change. Review Terraform plans before applying them to the live backend.

## Live application

**EverShop storefront (Application Load Balancer):**

[http://evershop-aws-platform-alb-821143649.ap-south-1.elb.amazonaws.com/](http://evershop-aws-platform-alb-821143649.ap-south-1.elb.amazonaws.com/)

This is the ALB's **HTTP** endpoint. A custom domain, Route 53 failover and an ALB ACM certificate were not configured in the reported deployment.

**Product-image CloudFront distribution:**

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

```mermaid
flowchart TB
    Customer["Customer browser"]

    subgraph Region["AWS Region: ap-south-1 (Mumbai)"]
      subgraph VPC["Existing VPC 10.20.0.0/16"]
        WAF["Regional AWS WAFv2"]
        ALB["Application Load Balancer"]
        Rule["ALB listener / target-group routing"]
        subgraph AppAZ["Private application subnets — two AZs"]
          ASG["EC2 Auto Scaling Group"]
          ECS["ECS cluster on EC2"]
          App["EverShop v2.4.0 container"]
          ASG --> ECS --> App
        end
        subgraph DBSubnets["Isolated database subnets"]
          PG[("PostgreSQL 15.17<br/>EverShop database")]
          MySQL[("MySQL 8.4.13<br/>Secure-RDS assignment")]
        end
        Secrets["Secrets Manager"]
        WAF --> ALB --> Rule --> App
        App -->|"TLS / application data"| PG
        Secrets -. "runtime credentials" .-> App
        Secrets -. "rotated master credential" .-> MySQL
      end

      Images[("Private S3 product-image bucket")]
      Quarantine[("Private S3 quarantine bucket")]
      Scanner["Pattern-based malware scanner"]
      Processor["Regional Lambda image processor<br/>Pillow / WebP"]
      Build["CodeBuild"]
      ECR[("Immutable ECR repository")]
      Maintenance[("S3 maintenance site")]
      Build -->|"image push"| ECR
      ECR -->|"task image"| App
      Images --> Scanner
      Scanner -->|"flagged test objects"| Quarantine
      Images --> Processor
      Images -->|"private origin / OAC"| CF
    end

    CF["CloudFront distribution<br/>OAC + signed URLs + Functions"]
    Customer -->|"HTTP storefront"| WAF
    CF -->|"HTTPS product assets"| Customer
    BuildSource["Versioned source archive"]
    BuildSource --> Build
    Maintenance -. "maintenance content" .-> Customer
```

### Request and deployment paths

**EverShop application traffic**

```mermaid
sequenceDiagram
    participant U as Customer
    participant W as Regional WAF
    participant L as ALB
    participant T as ECS target group
    participant E as EverShop container
    participant P as PostgreSQL

    U->>W: HTTP request
    W->>L: Allowed request
    L->>T: Forward to active target group
    T->>E: Dynamic host port
    E->>P: TLS database query
    P-->>E: Result
    E-->>U: HTML / application response
```

**Container release path**

```mermaid
flowchart LR
    Source["Source archive / build input"] --> CB["CodeBuild"]
    CB --> Image["Docker image<br/>commit-SHA tag"]
    Image --> Registry["ECR<br/>immutable tags + scan-on-push"]
    Registry --> TaskDef["ECS task definition"]
    TaskDef --> Green["Green target group"]
    Green --> Health{"ALB health checks"}
    Health -->|"healthy"| Shift["Shift production traffic"]
    Health -->|"unhealthy"| Rollback["Keep previous revision / rollback"]
    Shift --> Live["EverShop service"]
    Trigger["Build invocation"] --> CB
```

**Private product-image path**

```mermaid
flowchart LR
    Admin["Store / admin upload"] -->|"presigned PUT"| S3[("Private S3 images")]
    S3 --> Scan["Pattern-based scanner"]
    Scan -->|"flagged"| Q[("Quarantine bucket")]
    S3 --> OAC["CloudFront OAC"]
    OAC --> CF["CloudFront + viewer Functions"]
    CF --> Browser["Customer browser"]
    Browser --> Optimizer["EverShop /images optimizer"]
    Optimizer --> Browser
    Lambda["Regional Pillow WebP processor"] -.-> S3
```

---

## Six-task implementation summary

All six workstreams have been implemented and exercised at the deployed lab scope. The architecture uses the services and deployment approaches available to this AWS Free Account Plan environment.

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

## Key AWS resources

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

The Terraform state was reported to contain 108 entries during the final infrastructure audit. That count is a state-entry count, not a guarantee that every entry is a separately billable AWS resource.

---

## Free Account Plan and cost controls

The last user-provided aws freetier get-account-plan-state response reported:

| Field | Last confirmed value |
|---|---|
| Plan type | FREE |
| Plan status | ACTIVE |
| Remaining credits | **USD 179.99994** |
| Expiration | 2027-05-22T04:00:48.159Z |

Check the current balance before additional deployment work:

```powershell
aws freetier get-account-plan-state --profile evershop-terraform --region us-east-1 --output json
```

A prior gross list-price estimate for the continuously running environment was approximately **USD 146.18/month** before credit coverage, usage variation and data-transfer/LCU charges. This is an estimate, not measured credit burn. Cost Explorer's reported USD 0.00 is not proof that running services have no cost.

Recurring cost drivers include the NAT Gateway and public IPv4, both RDS instances, ALB, one On-Demand EC2 instance, WAF, storage, logs and data transfer. Monitor the account-plan credit balance and billing console. Stop or scale down lab resources only after considering the effect on the live storefront and acceptance tests.

### Account-plan and service limitations encountered

The implementation reports recorded these limitations or service errors in this account/sprint:

- Multi-AZ RDS was not used; both databases are Single-AZ.
- CodeDeploy returned SubscriptionRequiredException; native ECS deployment was used.
- S3 Object Lambda was not used; regional Lambda image processing was substituted.
- Lambda@Edge was not used; CloudFront Functions and regional Lambda were substituted.
- AWS Fault Injection Service was not used; controlled manual resilience tests were performed.
- Cross-region CloudFront ACM/WAF configuration was not completed.
- t3.medium/t3a.medium launch attempts returned InvalidParameterCombination; the deployed capacity used c7i-flex.large and m7i-flex.large.

These are recorded implementation constraints, not a general statement that every AWS Free Plan account has identical service eligibility.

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

## Safe operating rules

1. Keep the AWS account on the existing Free Account Plan unless the account owner explicitly chooses otherwise.
2. Never run terraform destroy against the shared environment.
3. Inspect Terraform plans for replacement and deletion actions before applying.
4. Never commit .env, credentials, database passwords, private keys, Terraform state or plan files.
5. Keep databases private and use Secrets Manager references rather than plaintext secrets in task definitions.
6. Do not disable WAF, S3 Block Public Access, OAC or TLS enforcement to make a test pass.
7. Use immutable ECR image tags and retain a known-good task definition for rollback.
8. Test checkout UI without placing a real order or charging a payment method.
9. Re-run live AWS state checks before describing the environment as healthy or production-ready.

## Original project execution guide

For the original step-by-step scaffold workflow, see the [Complete execution playbook](docs/COMPLETE-EXECUTION-PLAYBOOK.md).

---

**Status summary:** All six AWS task workstreams have been implemented and demonstrated in the deployed lab scope: secure database infrastructure, a populated EverShop storefront on ECS, private product-image storage and processing, mixed Auto Scaling with resilience tests, Regional WAF protection, and CloudFront OAC/signed asset delivery. Account-compatible service alternatives were used where applicable. The report describes the actual deployed architecture and tested behaviours.