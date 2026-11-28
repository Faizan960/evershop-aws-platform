# Evershop AWS Platform — Six-Task AWS Deployment Lab

A Terraform-based AWS e-commerce deployment lab using the official **EverShop v2.4.0** application. The environment was deployed in **AWS Mumbai (ap-south-1)** and tested against the six infrastructure workstreams in the project brief.

> **Deployment snapshot:** 28 November 2026  
> **Account plan:** AWS Free Account Plan (FREE / ACTIVE at the last check)  
> **Application:** EverShop v2.4.0 + PostgreSQL 15.17  
> **Infrastructure:** VPC, RDS, ECS on EC2, ALB, ECR, S3, Lambda, WAFv2, CloudFront and Auto Scaling

## Important: live deployment state vs GitHub source state

This README records the deployed AWS environment and the execution evidence supplied during the implementation sprint. During this README update, the GitHub remote did **not** contain the local execution branch **agent/evershop-six-task-implementation** or its recent local commits. The README update is being committed to **main**; it does **not** publish the remaining local Terraform, application, Docker, test or report changes.

Consequently:

- The live AWS environment has more deployed functionality than the code currently visible on GitHub **main**.
- The local execution branch must still be pushed to GitHub before a fresh clone can reproduce the deployed state.
- Treat the resource IDs and test results below as a dated deployment record. Re-run the AWS read-only audit before relying on them for a later deployment.
- Do not run Terraform apply from the older **main** branch against the live state until the deployment branch and state configuration have been reconciled.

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
    GitHub["GitHub repository<br/>OAuth connection pending"]
    Pipeline["CodePipeline<br/>not yet configured"]
    GitHub -. "authorized connection required" .-> Pipeline
    Pipeline -.-> Build
    Maintenance -. "DNS failover target pending domain" .-> Customer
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
    GitHub["GitHub CodeConnections"] -. "OAuth still pending" .-> Pipe["CodePipeline"]
    Pipe -.-> CB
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

## Six-task implementation and compliance

Status labels are scoped to what was actually tested. **PASS within scope** does not mean that an unsupported or user-dependent acceptance criterion was fulfilled.

| Task | Current assessment | Verified work | Remaining gap |
|---|---|---|---|
| 1. Secure RDS | **PASS within Single-AZ scope** | MySQL IAM auth, TLS, Secrets Manager rotation, private networking and PITR restore test | Multi-AZ was not deployed |
| 2. ECS / ECR / CI/CD | **Application deployed; CI/CD partial** | EverShop v2.4.0, PostgreSQL, ECS, ALB, ECR, CodeBuild, native ECS blue/green previously verified | GitHub CodeConnections / CodePipeline pending; re-read deployment strategy after latest task-definition revision |
| 3. S3 image platform | **PARTIAL** | Private buckets, presigned PUT/GET, lifecycle, Inventory, WebP and product-image delivery | Genuine ClamAV engine/signature database not deployed |
| 4. Auto Scaling / resilience | **PASS within tested scope** | Mixed-instance ASG, lifecycle hook, controlled instance replacement and AZ evacuation | Databases remain Single-AZ; AWS FIS not used |
| 5. DNS / ACM / WAF | **PARTIAL** | Regional WAFv2, managed common rules, rate rule, XSS block test and maintenance site | Registered domain, Route 53, DNS failover and ALB ACM certificate pending |
| 6. CloudFront / edge | **PARTIAL** | OAC, signed URLs, viewer Functions, HSTS, direct-S3 denial and cache HIT behaviour | CloudWatch CacheHitRate datapoints unavailable; Lambda@Edge not used |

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

**Native ECS blue/green:** native ECS BLUE_GREEN was successfully configured and traffic was previously observed shifted to the green target group. The later revision-7 update was described in the execution log as a rolling cutover; re-check the live service's strategy before claiming the latest revision has completed a new blue/green deployment.

**CI/CD:** CodeBuild builds were completed manually using an S3 source archive and pushed images to ECR. CodePipeline is **not operational** because GitHub CodeConnections authorization has not been completed (list-connections returned an empty list). CodeDeploy returned SubscriptionRequiredException; native ECS deployment strategy is the alternative used.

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

**Malware-scanning limitation**

The deployed scanner's test demonstrated pattern-based quarantine routing. A genuine ClamAV engine with a current .cvd signature database was **not** installed and verified. Do not describe the current pattern scanner as full antivirus protection.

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

**Boundary:** application compute replacement across AZs was tested. MySQL and PostgreSQL are still Single-AZ, so database AZ resilience is not claimed. AWS Fault Injection Service was not used.

### Task 5 — Regional WAF, maintenance site, DNS and HTTPS

**Implemented and tested**

- Regional WAFv2: evershop-aws-platform-alb-waf.
- Associated with the ALB.
- AWS managed common-rule set and a rate-based rule (configured threshold: 2,000 requests/IP in the reported configuration).
- XSS test payload was blocked with HTTP 403.
- Static S3 maintenance website was deployed.
- CloudFront HTTPS response included HSTS: max-age=31536000; includeSubDomains.

**Pending**

- No registered custom domain was supplied.
- Route 53 hosted zones: none reported.
- ACM certificates: none reported.
- Therefore custom DNS, DNS failover and an ALB regional ACM certificate were not configured.
- The current ALB storefront URL is HTTP. CloudFront HSTS evidence for product-image delivery does not make the ALB endpoint HTTPS.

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

CloudWatch AWS/CloudFront **Requests** datapoints were observed, but **CacheHitRate** returned an empty datapoint list. Cache HIT behaviour is demonstrated by X-Cache; a numerical CloudWatch hit-ratio measurement remains incomplete. Lambda@Edge was not deployed; CloudFront Functions and regional Lambda were used instead.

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

## Known gaps and next actions

| Priority | Gap | Required action |
|---|---|---|
| High | GitHub-triggered CI/CD | Authorize GitHub in AWS Developer Tools → Connections; provide the actual connection ARN; create and run CodePipeline |
| High | Deployment branch not on GitHub | Push agent/evershop-six-task-implementation and reconcile it with main before expecting a clone to reproduce the deployed environment |
| Medium | Favicon | public/favicon.ico was added locally; a candidate Docker build succeeded, but ECR push/deployment was not confirmed. The active bdb8537 image predates the fix and the last acceptance run still reported /favicon.ico as 404 |
| Medium | Real ClamAV | Build/deploy a genuine ClamAV scanner with current signatures and test clean/infected paths |
| Medium | Native ECS blue/green after revision 7 | Read back the live ECS service strategy and verify a fresh blue/green rollout/rollback |
| Medium | Local development login | Start the local app with its development dependencies/database and verify http://localhost:3000/account/login; local login was not independently verified |
| Medium | Login authentication | Page response was tested; successful valid-user authentication, session persistence and logout still need a safe test account |
| Medium | CloudFront CacheHitRate | Enable the required CloudFront additional metric and query populated datapoints |
| Domain-dependent | Route 53 / ACM / DNS failover | Supply a registered domain and complete DNS validation and failover configuration |
| Out of current scope | Multi-AZ RDS / FIS / Lambda@Edge / S3 Object Lambda | Retain documented alternatives or use a different eligible architecture/account when the requirement demands the original service |

### Favicon build note

A local source change added application/evershop/public/favicon.ico (local commit reported as 75066c1). A Docker build on the EC2 host produced a candidate image digest beginning sha256:ad66b771... The subsequent ECR push was not confirmed after the execution session ran out of AI credits. Do not mark the favicon as fixed in the live environment until the image is in ECR, deployed to ECS and /favicon.ico returns HTTP 200.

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

**Status summary:** The live AWS lab has a populated EverShop v2.4.0 storefront, PostgreSQL-backed application runtime, tested private product-image delivery, WAF protections, CloudFront signed asset access and controlled Auto Scaling resilience. Automated GitHub CI/CD, a custom domain, full ClamAV scanning, a verified deployed favicon fix, local development login and several optional/unsupported acceptance criteria remain open.