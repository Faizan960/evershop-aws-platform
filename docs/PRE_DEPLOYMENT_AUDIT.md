# Pre-Deployment Corrective Engineering Audit

## 1. EC2 Architecture Compatibility
- **Finding:** `modules/autoscaling/main.tf` uses the x86_64 ECS-optimized Amazon Linux 2023 AMI (`/aws/service/ecs/optimized-ami/amazon-linux-2023/recommended/image_id`) with `t3.micro` and `t3a.micro` (both `x86_64`).
- **Resolution:** `t4g.micro` (ARM64) is **excluded** from the launch template and mixed instances policy. Option A (`x86_64`-only) is enforced for this lab.

## 2. Database Permissions Separation
- **Finding:** Previous `init-rds-app-user.sql` granted DDL (`CREATE, ALTER, INDEX, REFERENCES`) to `evershop_app`.
- **Resolution:** Updated `scripts/init-rds-app-user.sql` to separate:
  - `evershop_app`: Runtime DML only (`SELECT, INSERT, UPDATE, DELETE`) with `AWSAuthenticationPlugin` and `REQUIRE SSL`.
  - `evershop_migrator`: Schema migration privileges (`SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, INDEX, REFERENCES, DROP`) with `AWSAuthenticationPlugin` and `REQUIRE SSL`.
- **IAM:** Existing `evershop-aws-platform-rds-connect` policy (scoped to `evershop_app`) is attached to `ecs_app` role.

## 3. Actual Evershop Application Verification
- **Finding:** `application/evershop` currently contains only a minimal Node.js HTTP health-check stub (`src/server.js` with `/health` and `/`). It does **not** contain the full Evershop commerce application (no product catalogue, cart, orders, or MySQL/PostgreSQL DB integration).
- **Status:** **NEEDS CORRECTION / USER INPUT REQUIRED** — Do not claim the commerce application is deployed until the actual Evershop codebase is integrated.

## 4. External Dependencies & User Inputs Required
- **GitHub CodeConnections:** Requires manual AWS Console OAuth authorization before CodePipeline can pull from `Faizan960/evershop-aws-platform`.
- **Domain Name & Route 53:** `domain_name` is currently `""` (empty); requires a registered domain and DNS delegation to create Route 53 hosted zone and ACM DNS validation records.
- **Cross-Region ACM (`us-east-1`) & CloudFront WAF:** Restricted/gated on the Free account plan; CloudFront currently uses `cloudfront_default_certificate = true`.

## Classification Summary
| Area | Classification | Notes |
| :--- | :--- | :--- |
| EC2 Architecture (`x86_64` only) | **PASS** | `t3.micro` + `t3a.micro` with `x86_64` AMI |
| Database Permissions Separation | **PASS** | `evershop_app` (DML) vs `evershop_migrator` (DDL) |
| Terraform 6-Stage Plans | **PASS** | All 6 stage plans generated cleanly; 0 existing resources modified |
| Actual Evershop Commerce App | **NEEDS CORRECTION** | Only health-check stub exists in `application/evershop` |
| GitHub CodeConnections / Domain / ACM | **USER INPUT REQUIRED** | Console OAuth & domain name needed |
| Multi-AZ RDS / FIS / S3 Object Lambda / Lambda@Edge | **UNSUPPORTED** | Free account plan / service restrictions |
