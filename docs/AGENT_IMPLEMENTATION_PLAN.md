# Agent Implementation Plan — Evershop AWS Platform

## Branch & Workflow
- **Branch:** `agent/evershop-six-task-implementation` (branched from `main`, no direct commits to `main`).
- **Terraform State:** Existing encrypted & versioned S3 backend (`evershop-aws-platform-tfstate-861754177663-20261128`, key `evershop/lab/terraform.tfstate`, `ap-south-1`).
- **Existing Baseline:** VPC (`vpc-06ec3a42709dcc045`), 6 subnets (public/app/db across `ap-south-1a`, `ap-south-1b`), 3 security groups (`alb`, `app`, `db`), 1 NAT Gateway (`nat-0c1e66b62bfb1e60f`), RDS MySQL 8.4.13 (`evershop-mysql-lab`, `db.t4g.micro`, Single-AZ, IAM auth enabled, Secrets Manager rotation), and IAM policy `evershop-aws-platform-rds-connect`.

## Task-by-Task Implementation Plan

### Task 1 — Secure RDS Deployment with IAM and Rotation
- **Reused:** `evershop-mysql-lab` (`db-WIL4KHOCGGKUQS427WZISCQPXY`), `sg-038bd0adf2877c681`, `evershop-aws-platform-rds-connect` IAM policy.
- **Missing / To Implement:**
  - Application IAM role (`evershop-app-role`) with `evershop-aws-platform-rds-connect` attached.
  - Database initialization script (`scripts/init-rds-app-user.sql` + `scripts/verify-rds-iam.ps1` / Node/Python helper) to create `evershop_app` with `AWSAuthenticationPlugin`, `REQUIRE SSL`, and least-privilege grants on `evershop.*`.
  - Dynamic IAM auth token generation in application startup/DB connector.
- **Free Plan Restrictions:** Single-AZ only (no Multi-AZ).
- **Completion Criteria:** `evershop_app` connects via IAM token over TLS; master secret rotation verified without exposing secrets; PITR validated (already tested).

### Task 2 — Immutable E-commerce Deployment with ECS and ECR
- **Reused:** VPC, public subnets (ALB), private app subnets (ECS EC2 instances), `sg-02f8bd09937409fa3` (ALB), `sg-066e6af49c5411e58` (App).
- **Missing / To Implement:**
  - `application/evershop/`: `Dockerfile`, `package.json`, health-check endpoint `/health`, RDS IAM token helper, S3 pre-signed URL helper, unit tests.
  - Terraform modules: `modules/ecr_ecs` (ECR repo with scan-on-push & lifecycle policy, ECS cluster, task definition, ECS service with CodeDeploy controller), `modules/alb` (ALB, blue/green target groups, HTTP/HTTPS listeners), `modules/cicd` (CodeBuild, CodePipeline, CodeDeploy app & deployment group, SSM Parameter Store).
  - `ci-cd/buildspec.yml`, `ci-cd/appspec.yml`, `ci-cd/taskdef.json`.
- **Completion Criteria:** `terraform validate` & `terraform plan` pass; Docker image & CodePipeline specs ready; immutable commit-SHA tagging configured.

### Task 3 — Advanced S3 Product Image Storage
- **Reused:** Existing IAM & VPC.
- **Missing / To Implement:**
  - Terraform module `modules/s3_images`: Private product-image bucket (bucket-owner-enforced, SSE-S3/KMS, public access block, versioning, Intelligent-Tiering + Glacier Flexible Retrieval lifecycle, S3 Inventory, S3 event notifications), Quarantine bucket/prefix.
  - `lambda/malware-scanner/`: ClamAV-based Lambda scanner (or EFS/layer-backed ClamAV) + quarantine/clean tagging.
  - `lambda/image-processor/`: Regional Lambda endpoint for WebP conversion & thumbnail generation (substituting S3 Object Lambda, which is unavailable for new customers).
- **Completion Criteria:** Buckets, lifecycle rules, inventory, event notifications, and Lambda functions defined in Terraform and tested locally.

### Task 4 — Auto Scaling with Mixed Instances and Resilience Testing
- **Reused:** Private app subnets, `sg-066e6af49c5411e58`, ALB target groups.
- **Missing / To Implement:**
  - Terraform module `modules/autoscaling`: Launch template (IMDSv2, ECS-optimized AMI, user-data warm-up), Mixed Instances Policy (On-Demand + Spot, e.g., `t3.micro`/`t3a.micro`/`t4g.micro`), Lifecycle hooks (warm-up & DB migration), Target tracking scaling policies (CPU & ALB `RequestCountPerTarget`), ELB health checks.
  - `scripts/resilience-test.ps1`: Safe manual instance-termination and AZ-evacuation test script (substituting AWS FIS, unavailable on Free plan).
- **Completion Criteria:** ASG, mixed instances, lifecycle hooks, and scaling policies in Terraform; resilience test script documented and syntax-checked.

### Task 5 — Route 53, ACM, WAF and HTTPS
- **Reused:** ALB (`modules/alb`).
- **Missing / To Implement:**
  - Terraform module `modules/dns_waf`: Route 53 hosted zone (conditional on domain availability), ACM certificate (`ap-south-1` for ALB, `us-east-1` for CloudFront if permitted), ALB HTTPS listener with HTTP-to-HTTPS redirect, HSTS response headers, Regional AWS WAFv2 WebACL (AWS Managed Common Rule Set / OWASP + rate-based rule), static maintenance S3 website & DNS failover record.
- **Completion Criteria:** Regional WAFv2, HTTPS redirect, HSTS headers, and maintenance fallback configured in Terraform; CloudFront WAF limitations documented.

### Task 6 — CloudFront with OAC, Signed URLs and Edge Enhancements
- **Reused:** Private S3 product-image bucket (`modules/s3_images`), regional image-processor Lambda.
- **Missing / To Implement:**
  - Terraform module `modules/cloudfront`: CloudFront distribution with S3 Origin Access Control (OAC), cache policies, origin request policies, query-string filtering, signed URLs (CloudFront key group / public key), CloudFront Functions for cache-control headers & malicious request filtering.
  - `lambda/edge-functions/`: CloudFront Function JS code + unit tests.
  - Cache hit-ratio reporting script/query (`scripts/cloudfront-metrics.ps1`).
- **Completion Criteria:** CloudFront OAC, signed URLs, CloudFront Functions, and cache policies defined in Terraform; Lambda@Edge deviation documented.
