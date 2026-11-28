# Cost and Resource Register — `ap-south-1` Pricing (Revised)

> All prices are `ap-south-1` list prices. 12-month free-tier allowances are **not** applied — this account uses the AWS Free Account Plan. Only Always Free allowances are credited.

## Existing Recurring Resources
| Resource | Identifier | Monthly Cost |
|---|---|---|
| NAT Gateway (1 AZ) | `nat-0c1e66b62bfb1e60f` | ~\$32.40/mo (\$0.045/hr × 720h) + \$0.045/GB data |
| Public IPv4 (EIP on NAT) | `eipalloc-02006cd69c6011712` | ~\$3.65/mo (\$0.005/hr × 730h) |
| RDS MySQL 8.4.13 (`db.t4g.micro`, 20 GiB gp3, Single-AZ) | `evershop-mysql-lab` | ~\$12.41/mo (instance) + ~\$2.30/mo (storage) = **~\$14.71/mo** |
| S3 Remote State bucket | `evershop-aws-platform-tfstate-…` | <\$0.10/mo |
| **Existing subtotal** | | **~\$50.86/mo** |

## Proposed New Resources (68 unique in current full-stack plan)
| Stage | Module(s) | Key Billable Items | Estimated Monthly Cost |
|---|---|---|---|
| **1 — IAM + SSM + Bootstrap** | `database_iam` (15) | 4 IAM Roles, 5 Policy Attachments, 1 Instance Profile, 3 SSM Params, 1 IAM Role Policy, 1 Lambda (VPC, invoked once) | **\$0.00** (IAM/SSM Always Free; Lambda 1M reqs/mo Always Free) |
| **2 — ALB + ECS + CI/CD** | `alb` (4), `ecr_ecs` (6), `cicd` (11) | 1 ALB, 2 Target Groups, 1 Listener, ECR Repo+Policy, ECS Cluster+TaskDef+Service, CW Log Group, CodeBuild+CodeDeploy+CodePipeline IAM (Pipeline gated on `codestar_connection_arn`), S3 Artifacts bucket | ~\$16.20/mo (ALB) + ~\$0.50/mo (CW Logs at lab volume) + \$1.00/mo (when CodePipeline enabled) = **~\$16.70–\$17.70/mo** |
| **3 — S3 Images + Lambda** | `s3_images` (17) | 2 S3 Buckets (images + quarantine), Versioning, Lifecycle, Inventory, Notifications, 2 Lambda Functions (Python 3.12), Function URL, S3 Invoke Permission | <\$1.00/mo at lab volume |
| **4 — Auto Scaling** | `autoscaling` (5) | Launch Template, ASG (1 `c7i-flex.large` On-Demand base + `m7i-flex.large` Spot fallback), TG Attachment, 2 Scaling Policies | Free-Tier-eligible `c7i-flex.large` (list ~\$0.077/hr / ~\$56/mo if outside Free Tier; 2 vCPU, 4 GiB RAM) |
| **5 — WAF + DNS** | `dns_waf` (5) | Regional WAFv2 WebACL (2 managed/rate rules), WAF-ALB Association, S3 Maintenance Bucket + Website + Object | ~\$7.00/mo (\$5 WebACL + \$1/rule × 2) |
| **6 — CloudFront** | `cloudfront` (6) | CF Distribution (default domain), OAC, 2 CF Functions, Cache Policy, S3 Bucket Policy | ~\$0.00–\$1.00/mo at lab volume |
| **New subtotal (current 68-resource plan)** | | | **~\$55.07–\$56.07/mo** |

## Optional / Pending Approval Additions
| Resource | Purpose | Estimated Monthly Cost |
|---|---|---|
| RDS PostgreSQL 15 (`db.t4g.micro`, 20 GiB gp3, Single-AZ) | Official `@evershop/evershop` app database (Task 2) | ~\$14.71/mo + \$0.40/mo Secrets Manager = **~\$15.11/mo** |

## Grand Total (Current 68-Resource Plan + Existing)
| | Monthly Estimate |
|---|---|
| Existing (`nat-0c1e66b62bfb1e60f` + `evershop-mysql-lab`) | ~\$50.86 |
| Proposed new (68 resources, with `t3.medium` ECS node) | ~\$55.07–\$56.07 |
| **Combined total** | **~\$105.93–\$106.93/mo** |
| **With optional PostgreSQL 15 RDS** | **~\$121.04–\$122.04/mo** |
