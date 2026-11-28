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

## Proposed New Resources (68 unique after bootstrap addition)
| Stage | Module(s) | Key Billable Items | Estimated Monthly Cost |
|---|---|---|---|
| **1 — IAM + SSM + Bootstrap** | `database_iam` | 3 IAM Roles, 4 Policy Attachments, 1 Instance Profile, 3 SSM Params, 1 IAM Policy, 1 IAM Role Policy, 1 Lambda (VPC, invoked once) | **\$0.00** (IAM/SSM Always Free; Lambda 1M reqs/mo Always Free) |
| **2 — ALB + ECS + CI/CD** | `alb`, `ecr_ecs`, `cicd` | 1 ALB, 2 Target Groups, 1 Listener, ECR Repo+Policy, ECS Cluster+TaskDef+Service, CW Log Group, CodeBuild+CodeDeploy+CodePipeline, S3 Artifacts bucket | ~\$16.20/mo (ALB) + ~\$1.00/mo (CodePipeline) + ~\$0.50/mo (CW Logs at lab volume) = **~\$17.70/mo** |
| **3 — S3 Images + Lambda** | `s3_images` | 2 S3 Buckets (images + quarantine), Versioning, Lifecycle, Inventory, Notifications, 2 Lambda Functions (Python 3.12), Function URL | <\$1.00/mo at lab volume |
| **4 — Auto Scaling** | `autoscaling` | Launch Template, ASG (1 `t3.micro` On-Demand + Spot), 2 Scaling Policies | ~\$7.59/mo (`t3.micro` On-Demand \$0.0104/hr) → lower with Spot |
| **5 — WAF + DNS** | `dns_waf` | Regional WAFv2 WebACL (2 managed/rate rules), WAF-ALB Association, S3 Maintenance Bucket + Website + Object | ~\$7.00/mo (\$5 WebACL + \$1/rule × 2) |
| **6 — CloudFront** | `cloudfront` | CF Distribution, OAC, 2 CF Functions, Cache Policy, S3 Bucket Policy | ~\$0.00–\$1.00/mo at lab volume |
| **New subtotal** | | | **~\$33.70–\$34.70/mo** |

## Grand Total (All Running Resources)
| | Monthly Estimate |
|---|---|
| Existing | ~\$50.86 |
| Proposed new | ~\$33.70 |
| **Combined total** | **~\$84.56/mo** |

> **⚠️ The largest single cost driver is the existing NAT Gateway (~\$32.40/mo). This was deployed before this engagement and must not be deleted.**
