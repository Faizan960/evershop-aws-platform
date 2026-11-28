# EverShop AWS Platform

Infrastructure and application evidence for a six-task AWS deployment of EverShop 2.4.0 in `ap-south-1`. This repository distinguishes verified resources from work that remains blocked or pending.

![EverShop AWS Platform Architecture](docs/assets/evershop-aws-architecture.svg)

## Live application

- Storefront: http://evershop-aws-platform-alb-821143649.ap-south-1.elb.amazonaws.com/
- ECS cluster: `evershop-aws-platform-cluster`
- ECS service: `evershop-aws-platform-service`
- ECR: `861754177663.dkr.ecr.ap-south-1.amazonaws.com/evershop-aws-platform-app`
- Product CloudFront: https://d2jgr77l1nhmsi.cloudfront.net
- Primary region: `ap-south-1`

The public storefront is currently HTTP. A custom domain and HTTPS certificate remain pending.

## Implementation status

| Task | Status | Verified result |
|---|---|---|
| 1. Secure RDS MySQL | PASS / Single-AZ constraint | Private encrypted `evershop-mysql-lab`, MySQL 8.4.13, IAM auth, TLS, DML-only app user, migrator role and PITR restore evidence. Multi-AZ is not available in the reported Free Plan environment. |
| 2. EverShop ECS, ECR and CI/CD | PASS with PARTIAL CI/CD | PostgreSQL 15.17, ECS on EC2, ALB, immutable ECR, CodeBuild and task deployment pass. CodePipeline GitHub OAuth is pending; automatic GitHub CI/CD is not claimed. |
| 3. S3 product storage | PASS | Private versioned/encrypted bucket and quarantine bucket, inventory, lifecycle, presigned transfers, Pillow WebP Lambda and CloudFront OAC pass. |
| 4. Auto Scaling and resilience | PASS | Mixed On-Demand/Spot ASG, CPU and ALB scaling, 120-second lifecycle and controlled replacement/AZ evacuation pass. |
| 5. WAF, DNS and HTTPS | PARTIAL | Regional WAF on ALB passes XSS blocking and maintenance-site hosting exists. Route 53, custom domain and ACM HTTPS remain pending because no registered domain was supplied. |
| 6. CloudFront delivery | PASS with metric constraint | OAC, signed URLs, key group, two viewer functions, HSTS and cache behavior pass. CloudWatch cache-hit datapoints are empty; request datapoints exist. |

## Architecture and data flow

The customer reaches the regional WAF and ALB over HTTP, then routes to EverShop tasks on ECS EC2 capacity in private application subnets. EverShop uses a separate PostgreSQL RDS instance for application data and the MySQL RDS instance only for the secure-database security assignment. ECS receives database and configuration values through Secrets Manager and SSM Parameter Store.

Product images use private S3 buckets. CloudFront uses Origin Access Control to deliver approved objects, while signed URL validation controls restricted delivery. A regional Lambda performs Pillow WebP conversion and a separate pattern-based scanner moves suspicious objects to quarantine. The malware control is pattern-based only and is not presented as genuine ClamAV protection.

## EverShop deployment

The official `@evershop/evershop` package is pinned to 2.4.0. Images are immutable in ECR and deployed through ECS task definition revisions.

Current deployment evidence:

- ECS task definition: revision 8 references image tag `75066c1`
- Favicon image digest: `sha256:8322d270b20e4bdc3a00b1d75abfe1682c820c7d5d8a82d5d41238bbee38f806`
- Revision 7 remains available for rollback
- Task CPU: 512; memory: 1536 MB
- `EVERSHOP_HOME_URL` is retained in the task definition
- ECS native deployment is used through the existing service configuration

Production routes already verified previously include the storefront, category, search, thermos product, cart and login routes. Final browser evidence must be retained separately and should not be inferred from a single HTTP status check.

## Database and security separation

- **EverShop database:** PostgreSQL 15.17 in private database subnets.
- **Security-assignment database:** `evershop-mysql-lab`, MySQL 8.4.13, private, encrypted and IAM-authenticated.
- Both databases are Single-AZ in the reported AWS Free Plan environment.
- PostgreSQL TLS is enabled and PostgreSQL credentials are sourced from Secrets Manager.
- S3 and ECS runtime permissions are attached only to the relevant application/task roles.
- Public S3 access and SSH/RDP database exposure are not enabled.

## Auto Scaling and resilience

The ECS ASG uses On-Demand `c7i-flex.large` capacity with `m7i-flex.large` Spot fallback in a mixed-instance configuration. ALB-request and CPU policies control scaling. A controlled instance replacement passed in 125 seconds and controlled AZ evacuation from `ap-south-1b` to `ap-south-1a` passed before the original two-AZ configuration was restored.

## Local development

Port 3000 was not listening during verification. Starting the local EverShop package exited before listening because no local database password was configured:

```text
SASL: SCRAM-SERVER-FIRST-MESSAGE: client password must be a string
```

Use a local PostgreSQL instance and local, non-production credentials. Do not copy the AWS production database password or Secrets Manager values into this repository.

```powershell
cd application/evershop
$env:DB_HOST="127.0.0.1"
$env:DB_PORT="5432"
$env:DB_NAME="evershop"
$env:DB_USER="evershop_local"
$env:DB_PASSWORD="<your-local-only-password>"
$env:DB_SSLMODE="disable"
$env:NODE_ENV="development"
npm install
npx evershop install
npx evershop build
npm start
```

Then test `http://localhost:3000/account/login` and confirm PostgreSQL and migrations separately. This is independent of the deployed AWS application.

## Safe operating instructions

Use the `evershop-terraform` AWS CLI profile and set the AWS region explicitly.

```powershell
aws configure list-profiles
$env:AWS_PROFILE="evershop-terraform"
$env:AWS_REGION="ap-south-1"
aws sts get-caller-identity
```

Terraform validation from the infrastructure directory:

```powershell
cd infrastructure/terraform
terraform validate
terraform state list
```

Never commit `.env`, credentials, private keys, `terraform.tfvars`, Terraform state, Terraform plans or browser profiles. Never add broad AdministratorAccess permissions or create AWS access keys for application roles.

## Outstanding blockers

- GitHub CodeConnections OAuth remains pending, so GitHub CI/CD is not automatic.
- Route 53/custom domain and ALB ACM HTTPS remain pending because no registered domain was supplied.
- Genuine ClamAV and a current signature database are not deployed.
- CloudWatch `CacheHitRate` returned no datapoints; `Requests` contains datapoints.
- Multi-AZ remains unavailable for both databases in the reported Free Plan environment.
- The local EverShop login needs a working local PostgreSQL migration/database before browser login can pass.

## Evidence and runbooks

- [Complete execution playbook](docs/COMPLETE-EXECUTION-PLAYBOOK.md)
- [Architecture decision](docs/EVERSHOP_ARCHITECTURE_DECISION.md)
- [Deployment runbook](docs/DEPLOYMENT_RUNBOOK.md)
- [Acceptance checklist](tests/ACCEPTANCE-CHECKLIST.md)
- [Deployment evidence](docs/DEPLOYMENT_EVIDENCE.md)
- [Final completion report](docs/FINAL_COMPLETION_REPORT.md)
- [Cost and resource register](docs/COST_AND_RESOURCE_REGISTER.md)
- [Safety and cost constraints](docs/SAFETY-AND-COST.md)

## Repository structure

- `application/evershop/`: EverShop 2.4.0 container application
- `infrastructure/terraform/`: AWS infrastructure and modules
- `lambda/`: image processing, malware scanning and RDS helpers
- `ci-cd/`: buildspec and ECS deployment descriptors
- `scripts/`: verification and resilience scripts
- `docs/assets/`: static architecture artwork
- `tests/`: acceptance criteria and test evidence
