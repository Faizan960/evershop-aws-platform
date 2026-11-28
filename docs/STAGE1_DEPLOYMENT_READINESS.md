# Stage 1 Deployment Readiness Report

**Date:** 2026-11-28  
**Branch:** `agent/evershop-six-task-implementation`  
**Saved Plan:** `infrastructure/terraform/plans/stage1-final.tfplan`  
**Plan Summary:** `Plan: 15 to add, 0 to change, 0 to destroy.`  
**Overall Verdict:** **PASS — Stage 1 is ready for explicit human deployment approval.**

---

## 1. AWS Identity Verification — **PASS**
- **Command:** `aws sts get-caller-identity --profile evershop-terraform`
- **Account ID:** `861754177663`
- **IAM Identity:** `arn:aws:iam::861754177663:user/evershop-deployer` (`UserId: AIDA4RJENHB7ULBQAMVOW`)
- **Root credentials used:** No.

## 2. Terraform Backend Verification — **PASS**
- **Backend:** Encrypted & versioned S3 (`evershop-aws-platform-tfstate-861754177663-20261128`, key `evershop/lab/terraform.tfstate`, region `ap-south-1`, `use_lockfile = true`).
- **Workspace:** `default`.
- **Remote State:** Accessible; 27 existing resources verified via `terraform state list`. No backend changes or migrations performed.

## 3. Bootstrap Lambda Package & Dependency Audit — **PASS**
- **Source:** `lambda/rds-bootstrap/handler.py` (Python 3.12 runtime).
- **Dependencies:** `PyMySQL` (`pymysql` 1.2.4) and Amazon RDS `ap-south-1-bundle.pem` CA certificate are vendored directly into `lambda/rds-bootstrap/package/`. `boto3` is provided by the AWS Lambda Python 3.12 runtime.
- **Deployment ZIP Inspection (`infrastructure/terraform/modules/database_iam/rds-bootstrap.zip`):**
  - Total entries: **46**
  - `handler.py`: **Present (`True`)**
  - `pymysql/`: **Present (`True`)**
  - `ap-south-1-bundle.pem`: **Present (`True`)**
- **Security & Resilience:**
  - TLS verified against `ap-south-1-bundle.pem`.
  - Timeouts configured: `connect_timeout=10`, `read_timeout=30`, `write_timeout=30`.
  - Supports explicit `action: "bootstrap"` and `action: "verify"`.
  - Secret values and DB passwords are never logged or returned in responses.

## 4. IAM Least-Privilege Review — **PASS**
- **Bootstrap Role (`evershop-aws-platform-rds-bootstrap-role`):**
  - Attached managed policy: `AWSLambdaVPCAccessExecutionRole` (ENI & CloudWatch Logs permissions only).
  - Inline policy (`evershop-aws-platform-bootstrap-secrets`): `secretsmanager:GetSecretValue` scoped **exclusively** to `arn:aws:secretsmanager:ap-south-1:861754177663:secret:rds!db-fa2ec776-463e-4af5-98dc-5fd82cafa975-RTCBUj`. No `secretsmanager:*`, no `iam:*`, no `rds:*`.
- **Application Role (`evershop-aws-platform-ecs-app-role`):**
  - Attached existing policy `evershop-aws-platform-rds-connect`: scoped to `rds-db:connect` on `arn:aws:rds-db:ap-south-1:861754177663:dbuser:db-WIL4KHOCGGKUQS427WZISCQPXY/evershop_app`.

## 5. VPC Connectivity Review — **PASS**
- **Lambda VPC Config:** Private application subnets (`subnet-0e927ea5908a22cd0`, `subnet-07eedefbca9559ff1`) with existing App SG `sg-066e6af49c5411e58` (egress `0.0.0.0/0` via existing NAT Gateway `nat-0c1e66b62bfb1e60f` to Secrets Manager).
- **RDS Security Group (`sg-038bd0adf2877c681`):** Verified via `aws ec2 describe-security-groups` — TCP `3306` ingress is allowed **only** from `sg-066e6af49c5411e58`.
- **Public Access / NAT:** RDS remains `PubliclyAccessible=false`; no new NAT Gateway proposed.

## 6. Database SQL Review — **PASS (Task 1) / DOCUMENTED CONFLICT (Task 2)**
- **File:** `scripts/init-rds-app-user.sql`
- **`evershop_app`:** `AWSAuthenticationPlugin`, `REQUIRE SSL`, DML-only (`SELECT, INSERT, UPDATE, DELETE` on `evershop.*`).
- **`evershop_migrator`:** `AWSAuthenticationPlugin`, `REQUIRE SSL`, DDL+DML (`SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, INDEX, REFERENCES, DROP` on `evershop.*`).
- **IAM Note:** Existing `evershop-aws-platform-rds-connect` covers `evershop_app` only. If `evershop_migrator` uses IAM auth, add a separate scoped `rds-db:connect` policy for `.../evershop_migrator`.
- **EverShop PostgreSQL Conflict:** Official `@evershop/evershop` requires PostgreSQL 13+ (not MySQL). `evershop-mysql-lab` is preserved for Task 1; Task 2 EverShop requires a separate PostgreSQL 15 RDS (pending approval).

## 7. Lambda Invocation Security — **PASS**
- **Public URL:** None (`aws_lambda_function_url` not created for `rds_bootstrap`).
- **Resource Policy:** No unauthenticated `aws_lambda_permission` exists; only authorized IAM principals can invoke via `aws lambda invoke`.
- **Timeout & Logging:** `timeout = 60` seconds; logs to `/aws/lambda/evershop-aws-platform-rds-bootstrap` via `AWSLambdaVPCAccessExecutionRole`.

## 8. Fresh Stage 1 Terraform Plan Resource Inventory — **PASS**
**Plan File:** `infrastructure/terraform/plans/stage1-final.tfplan` (`15 to add, 0 to change, 0 to destroy`):
1. `module.database_iam.aws_iam_role.ecs_task_execution`
2. `module.database_iam.aws_iam_role.ecs_app`
3. `module.database_iam.aws_iam_role.ecs_instance`
4. `module.database_iam.aws_iam_role.rds_bootstrap`
5. `module.database_iam.aws_iam_instance_profile.ecs_instance`
6. `module.database_iam.aws_iam_role_policy.bootstrap_secrets`
7. `module.database_iam.aws_iam_role_policy_attachment.ecs_task_execution`
8. `module.database_iam.aws_iam_role_policy_attachment.app_rds_connect`
9. `module.database_iam.aws_iam_role_policy_attachment.ecs_instance_ec2`
10. `module.database_iam.aws_iam_role_policy_attachment.ecs_instance_ssm`
11. `module.database_iam.aws_iam_role_policy_attachment.bootstrap_vpc`
12. `module.database_iam.aws_lambda_function.rds_bootstrap`
13. `module.database_iam.aws_ssm_parameter.db_host`
14. `module.database_iam.aws_ssm_parameter.db_name`
15. `module.database_iam.aws_ssm_parameter.db_user`

## 9. Terraform & Application Test Results — **PASS**
- `terraform fmt -check -recursive infrastructure/terraform`: **PASS** (exit code 0)
- `terraform -chdir=infrastructure/terraform validate`: **PASS** (`Success! The configuration is valid.`)
- `python -m py_compile lambda/rds-bootstrap/handler.py`: **PASS** (exit code 0)
- `python -m unittest discover -s lambda/rds-bootstrap -p "test_*.py" -v`: **PASS** (4/4 tests passed: missing secret, invalid JSON, DB failure, idempotent bootstrap & redaction)
- `npm test --prefix application/evershop`: **PASS** (2/2 tests passed)
- **Git & Secret Hygiene:** `.tfplan` files are excluded by `.gitignore`; no secrets in repo.

## 10. Stage 4 Sizing Findings — **PASS**
- Updated `infrastructure/terraform/modules/autoscaling/main.tf` to replace `t3.small` (2 GiB RAM, tight after OS/ECS overhead) with `t3a.medium` (2 vCPU, 4 GiB RAM, x86_64) as Spot fallback alongside `t3.medium` (On-Demand primary).
- Stage 1 plan (`-target=module.database_iam`) is unaffected (`15 to add, 0 to change, 0 to destroy`).
- Stage 4 Spot fallback cost remains ~\$0.012–\$0.018/hr when scaled out; primary On-Demand `t3.medium` is ~\$30.37/mo (`ap-south-1`).

## 11. Remaining Blockers (for Later Stages, NOT Stage 1)
- **Stage 2:** Actual `@evershop/evershop` app integration + PostgreSQL 15 RDS approval + GitHub CodeConnections OAuth (`REQUIRES USER INPUT` / `NEEDS CORRECTION`).
- **Stage 5:** Custom domain + Route 53 + ACM (`REQUIRES USER INPUT`).

## 12. Expected Stage 1 Cost Exposure — **PASS**
- **Stage 1 Recurring Cost:** **\$0.00/mo** (IAM roles/policies, SSM Standard Parameters, and one-time Lambda invocation fall within Always Free allowances).
- **Existing Recurring Cost (Unchanged):** ~\$50.86/mo (NAT Gateway + EIP + `evershop-mysql-lab`).
