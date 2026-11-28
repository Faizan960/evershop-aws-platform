# MySQL IAM Authentication Verification & Smoke-Test Plan

**Date:** 2026-11-28  
**Branch:** `agent/evershop-six-task-implementation`  
**Account / Region:** `861754177663` / `ap-south-1`  
**Saved Plan:** `infrastructure/terraform/plans/smoke-test.tfplan` (`Plan: 4 to add, 0 to change, 0 to destroy.`)  
**Status:** **Hardened smoke-test Lambda & Terraform plan ready; awaiting explicit approval.**

---

## 1. User & Grant Verification Findings
From Stage 1 bootstrap execution (`docs/STAGE1_BOOTSTRAP_RESULTS.md`) and `scripts/init-rds-app-user.sql`:

| User | Host | Authentication Plugin | SSL Requirement | Expected Grants (`evershop.*`) |
| :--- | :--- | :--- | :--- | :--- |
| `evershop_app` | `%` | `AWSAuthenticationPlugin` | `REQUIRE SSL` (`ssl_type: ANY`) | `SELECT, INSERT, UPDATE, DELETE` |
| `evershop_migrator` | `%` | `AWSAuthenticationPlugin` | `REQUIRE SSL` (`ssl_type: ANY`) | `SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, INDEX, REFERENCES, DROP` |

## 2. IAM Policy Verification
- **Existing `evershop_app` Policy (`evershop-aws-platform-rds-connect`):**
  - Action: `rds-db:connect`
  - Resource: `arn:aws:rds-db:ap-south-1:861754177663:dbuser:db-WIL4KHOCGGKUQS427WZISCQPXY/evershop_app`
- **Additional Scoped IAM Permission Required for `evershop_migrator`:**
  A separate policy scoped to `rds-db:connect` on `arn:aws:rds-db:ap-south-1:861754177663:dbuser:db-WIL4KHOCGGKUQS427WZISCQPXY/evershop_migrator`.

## 3. Hardened TLS & IAM Smoke-Test Lambda (`lambda/rds-iam-smoke-test/handler.py`)
- **Fresh Token Generation:** Calls `boto3.client("rds").generate_db_auth_token(DBHostname=..., Port=3306, DBUsername="evershop_app", Region="ap-south-1")` per invocation (no token caching).
- **Explicit PyMySQL TLS Configuration:**
  - `ssl_ca=BUNDLED_CA_PATH` (`ap-south-1-bundle.pem`)
  - `ssl_verify_cert=True`
  - `ssl_verify_identity=True`
  - `connect_timeout=10`, `read_timeout=30`, `write_timeout=30`
- **Queries Executed (Single Connection, Closed in `finally:`):**
  1. `SELECT CURRENT_USER(), VERSION()`
  2. `SHOW STATUS LIKE 'Ssl_cipher'`
  3. `SHOW GRANTS FOR CURRENT_USER()`
- **Redaction:** Never logs or returns tokens, passwords, or secrets.
- **Deployment Package (`rds-iam-smoke-test.zip`):** Contains `handler.py`, `pymysql/`, and `ap-south-1-bundle.pem` (38 entries).

## 4. `db.t4g.micro` Memory & Connection Considerations
- `evershop-mysql-lab` runs on `db.t4g.micro` (1 GiB RAM).
- AWS documents additional memory overhead for IAM database authentication.
- **Guardrails:** Execute **only one** single-connection smoke test at a time; do not run concurrent smoke tests; monitor CloudWatch `FreeableMemory` and `DatabaseConnections`.

## 5. Temporary Terraform Plan & Cost Implications
**Plan File:** `infrastructure/terraform/plans/smoke-test.tfplan` (`4 to add, 0 to change, 0 to destroy`):
1. `module.rds_smoke_test.aws_iam_role.smoke_test` (`evershop-aws-platform-rds-smoke-test-role`)
2. `module.rds_smoke_test.aws_iam_role_policy_attachment.smoke_test_vpc` (`AWSLambdaVPCAccessExecutionRole`)
3. `module.rds_smoke_test.aws_iam_role_policy_attachment.smoke_test_rds` (`evershop-aws-platform-rds-connect`)
4. `module.rds_smoke_test.aws_lambda_function.smoke_test` (`evershop-aws-platform-rds-iam-smoke-test`)

- **Cost Implications:** **\$0.00** (IAM roles/attachments are free; single Lambda invocation is covered by Always Free 1M requests/month; reuses existing NAT Gateway).

## 6. Exact Test & Cleanup Procedure (Pending Approval)
```powershell
$env:AWS_PROFILE = "evershop-terraform"
# 1. Deploy temporary smoke-test Lambda (after explicit approval)
terraform -chdir="infrastructure/terraform" apply "plans/smoke-test.tfplan"

# 2. Invoke once and inspect non-sensitive output
$resp = Join-Path $env:TEMP "smoke-test-response.json"
aws lambda invoke --function-name evershop-aws-platform-rds-iam-smoke-test --region ap-south-1 --profile evershop-terraform $resp
Get-Content $resp

# 3. Clean up temporary resources immediately after verification
terraform -chdir="infrastructure/terraform" destroy "-target=module.rds_smoke_test" -auto-approve
```

---

## 7. Live Smoke-Test Execution Evidence (2026-11-28)
- **Pre-Test RDS `FreeableMemory`:** ~109–114 MB (0 active connections).
- **Invocation Result (`StatusCode: 200`):**
  - `current_user`: `evershop_app@%`
  - `version`: `8.4.13`
  - `ssl_cipher`: `TLS_AES_256_GCM_SHA384`
  - `grants`: `GRANT USAGE ON *.* TO 'evershop_app'@'%'`, `GRANT SELECT, INSERT, UPDATE, DELETE ON 'evershop'.* TO 'evershop_app'@'%'`
- **Post-Test RDS `FreeableMemory`:** ~108–113 MB (stable).
- **Cleanup:** Temporary `module.rds_smoke_test` (4 resources) destroyed via targeted `terraform destroy -target=module.rds_smoke_test` and disabled in `stacks.tf`.
