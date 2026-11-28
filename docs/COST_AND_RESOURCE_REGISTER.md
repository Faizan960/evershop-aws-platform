# Cost and Resource Register — Deployed AWS State (`ap-south-1`)

> **Important Financial Note:** `aws ce get-cost-and-usage` reported `$0.00` for `UnblendedCost`, `AmortizedCost`, and `NetUnblendedCost` (2026-11-01 to 2026-11-29). **This `$0.00` Cost Explorer output does NOT prove that running resources are free** — it reflects billing lag and/or Free Plan credit coverage. Exact remaining Free Plan credit balance is not exposed via IAM CLI (`ce`/`freetier`) and must be verified in the AWS Billing & Cost Management Console.

## 1. Deployed Recurring Resources (Live in Account `861754177663`)

| Resource | Live Identifier | On-Demand List Price (`ap-south-1`) | Free-Plan / Spot Notes |
| :--- | :--- | :--- | :--- |
| **NAT Gateway (1 AZ)** | `nat-0c1e66b62bfb1e60f` | ~\$32.40/mo (\$0.045/hr) + \$0.045/GB | Baseline (preserved) |
| **Public IPv4 (NAT EIP)** | `eipalloc-02006cd69c6011712` | ~\$3.65/mo (\$0.005/hr) | Baseline (preserved) |
| **RDS MySQL 8.4.13 (`db.t4g.micro`, 20 GiB gp3)** | `evershop-mysql-lab` | ~\$14.71/mo (~\$12.41 + \$2.30) | Baseline (preserved) |
| **RDS PostgreSQL 15.17 (`db.t4g.micro`, 20 GiB gp3)** | `evershop-pg-lab` | ~\$14.71/mo (~\$12.41 + \$2.30) | New (Task 2) |
| **Secrets Manager (2 RDS Secrets)** | `rds!db-...` (MySQL + PG) | \$0.80/mo (\$0.40 × 2) | Managed RDS secrets |
| **Application Load Balancer** | `evershop-aws-platform-alb` | ~\$16.20/mo (\$0.0225/hr) + LCU | New (Task 2) |
| **EC2 ASG (`1 × c7i-flex.large` On-Demand)** | `i-08584d0b7a7d1baf5` | ~\$56.21/mo (\$0.077/hr × 730h) | Free-Tier-eligible type; Spot fallback `m7i-flex.large` ~\$0.0466–\$0.0489/hr |
| **Regional WAFv2 WebACL (2 rules)** | `evershop-aws-platform-alb-waf` | \$7.00/mo (\$5 WebACL + \$1 × 2 rules) | New (Task 5) |
| **S3, Lambda, CloudFront, ECR, CodeBuild, SSM, IAM** | Various (`108` state entries total) | <\$1.50/mo at lab volume | Within Always Free allowances at low volume |

## 2. Estimated Gross List-Price Exposure (Before Free-Plan Credits)
- **Existing Baseline Subtotal:** ~\$50.76/mo (NAT Gateway + EIP + `evershop-mysql-lab`)
- **Newly Deployed Subtotal:** ~\$95.42/mo (PG RDS + Secrets + ALB + `c7i-flex.large` + WAFv2 + S3/CF)
- **Combined Gross List-Price Total (if left running 24/7):** **~\$146.18/mo** (~**\$4.87/day**).
- **Cost-Control Note:** Stopping/scaling ASG `DesiredCapacity=0` when idle saves ~\$56.21/mo; `evershop-pg-lab` can be stopped for up to 7 days when not testing.
