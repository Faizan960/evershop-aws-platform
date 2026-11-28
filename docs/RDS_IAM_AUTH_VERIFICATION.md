# MySQL IAM Authentication Verification & Smoke-Test Plan

**Date:** 2026-11-28  
**Branch:** `agent/evershop-six-task-implementation`  
**Account / Region:** `861754177663` / `ap-south-1`  
**Status:** **Read-only audit complete; IAM smoke-test Lambda prepared and awaiting approval.**

---

## 1. User & Grant Verification Findings
From Stage 1 bootstrap execution (`docs/STAGE1_BOOTSTRAP_RESULTS.md`) and `scripts/init-rds-app-user.sql`:

| User | Host | Authentication Plugin | SSL Requirement | Expected Grants (`evershop.*`) |
| :--- | :--- | :--- | :--- | :--- |
| `evershop_app` | `%` | `AWSAuthenticationPlugin` | `REQUIRE SSL` (`ssl_type: ANY`) | `SELECT, INSERT, UPDATE, DELETE` |
| `evershop_migrator` | `%` | `AWSAuthenticationPlugin` | `REQUIRE SSL` (`ssl_type: ANY`) | `SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, INDEX, REFERENCES, DROP` |

- **Note on Live `SHOW GRANTS`:** `evershop-mysql-lab` is in isolated private subnets (`PubliclyAccessible=false`), so `SHOW GRANTS FOR 'evershop_app'@'%'` and `SHOW GRANTS FOR 'evershop_migrator'@'%'` cannot be executed directly from the local workstation without a VPC-attached Lambda or bastion. The prepared smoke-test Lambda executes `SHOW GRANTS FOR CURRENT_USER()` upon approval.

## 2. IAM Policy Verification
- **Existing `evershop_app` Policy (`evershop-aws-platform-rds-connect`):**
  - Action: `rds-db:connect`
  - Resource: `arn:aws:rds-db:ap-south-1:861754177663:dbuser:db-WIL4KHOCGGKUQS427WZISCQPXY/evershop_app`
  - **Verified:** References exact RDS resource ID `db-WIL4KHOCGGKUQS427WZISCQPXY` and username `evershop_app`.
- **Additional Scoped IAM Permission Required for `evershop_migrator`:**
  To authenticate as `evershop_migrator` via IAM, a separate narrowly scoped policy is required (do not broaden `evershop-aws-platform-rds-connect` or `evershop-aws-platform-rds-bootstrap-role`):
  ```json
  {
    "Version": "2012-10-17",
    "Statement": [
      {
        "Sid": "ConnectAsEvershopMigrator",
        "Effect": "Allow",
        "Action": ["rds-db:connect"],
        "Resource": "arn:aws:rds-db:ap-south-1:861754177663:dbuser:db-WIL4KHOCGGKUQS427WZISCQPXY/evershop_migrator"
      }
    ]
  }
  ```

## 3. Prepared IAM Authentication Smoke-Test Implementation
- **Handler:** `lambda/rds-iam-smoke-test/handler.py`
- **Unit Tests:** `lambda/rds-iam-smoke-test/test_handler.py`
- **Behavior:**
  1. Calls `rds.generate_db_auth_token(DBHostname=..., Port=3306, DBUsername="evershop_app", Region="ap-south-1")`.
  2. Connects using `PyMySQL` with `ssl={"ca": "ap-south-1-bundle.pem"}` (Mumbai RDS CA bundle) and `connect_timeout=10`.
  3. Executes `SELECT CURRENT_USER(), VERSION()`, `SHOW STATUS LIKE 'Ssl_cipher'`, and `SHOW GRANTS FOR CURRENT_USER()`.
  4. Never logs or returns the authentication token.
- **Deployment Plan (Pending Approval):**
  - Deploy as a temporary VPC-attached Lambda (`evershop-aws-platform-rds-iam-smoke-test`) in private app subnets (`subnet-0e927ea5908a22cd0`, `subnet-07eedefbca9559ff1`) with SG `sg-066e6af49c5411e58`.
  - Attach a temporary execution role (`evershop-aws-platform-rds-smoke-test-role`) with `AWSLambdaVPCAccessExecutionRole` and `evershop-aws-platform-rds-connect` only.
  - Invoke once via AWS CLI, verify `CURRENT_USER()` = `evershop_app@%` and active TLS cipher, then destroy the temporary smoke-test Lambda/role.
