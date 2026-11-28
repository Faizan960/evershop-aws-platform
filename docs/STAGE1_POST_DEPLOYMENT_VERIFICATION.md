# Stage 1 Post-Deployment Audit and Bootstrap Preparation

**Date:** 2026-11-28  
**Branch:** `agent/evershop-six-task-implementation`  
**Account / Region:** `861754177663` / `ap-south-1` (`evershop-terraform` profile)  
**Status:** **PASS — Live Stage 1 verified; bootstrap command prepared and awaiting explicit approval.**

---

## 1. Live Lambda Verification — **PASS**
Inspected via `aws lambda get-function-configuration --function-name evershop-aws-platform-rds-bootstrap`:
- **FunctionName:** `evershop-aws-platform-rds-bootstrap`
- **Runtime:** `python3.12`
- **State:** `Active`
- **LastUpdateStatus:** `Successful`
- **Handler:** `handler.lambda_handler`
- **Timeout / MemorySize:** `60` seconds / `128` MB
- **Role:** `arn:aws:iam::861754177663:role/evershop-aws-platform-rds-bootstrap-role`
- **VpcConfig:**
  - `VpcId`: `vpc-06ec3a42709dcc045`
  - `SubnetIds`: `["subnet-07eedefbca9559ff1", "subnet-0e927ea5908a22cd0"]` (private application subnets)
  - `SecurityGroupIds`: `["sg-066e6af49c5411e58"]` (existing application SG)
- Matches approved Terraform configuration (`plans/stage1-final.tfplan`).

## 2. Lambda Security & IAM Verification — **PASS**
- **Function URL (`get-function-url-config`):** `ResourceNotFoundException` — **no public Function URL exists.**
- **Resource Policy (`get-policy`):** `ResourceNotFoundException` — **no unauthenticated resource-policy permissions exist.**
- **Attached Managed Policies (`evershop-aws-platform-rds-bootstrap-role`):**
  - `AWSLambdaVPCAccessExecutionRole` (`arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole`)
- **Inline Policy (`evershop-aws-platform-bootstrap-secrets`):**
  - Action: `secretsmanager:GetSecretValue`
  - Resource: `arn:aws:secretsmanager:ap-south-1:861754177663:secret:rds!db-fa2ec776-463e-4af5-98dc-5fd82cafa975-RTCBUj`
  - No `secretsmanager:*`, no `iam:*`, no `rds:*`. No secret values exposed.

## 3. SSM Parameter Verification — **PASS**
Inspected via `aws ssm get-parameters`:
| Name | Type | Value |
| :--- | :--- | :--- |
| `/evershop-aws-platform/db/host` | `String` | `evershop-mysql-lab.cdo4guykesa4.ap-south-1.rds.amazonaws.com` |
| `/evershop-aws-platform/db/name` | `String` | `evershop` |
| `/evershop-aws-platform/db/user` | `String` | `evershop_app` |

## 4. Network & Database Connectivity Verification — **PASS**
- Lambda runs in private application subnets (`subnet-0e927ea5908a22cd0`, `subnet-07eedefbca9559ff1`) with SG `sg-066e6af49c5411e58`.
- RDS SG `sg-038bd0adf2877c681` permits TCP `3306` **only** from `sg-066e6af49c5411e58`.
- RDS `evershop-mysql-lab` remains `available`, `PubliclyAccessible=false`, `IAMDatabaseAuthenticationEnabled=true`.
- Existing NAT Gateway `nat-0c1e66b62bfb1e60f` is `available` and reused for Secrets Manager egress.
- `ap-south-1-bundle.pem` is vendored inside the deployed Lambda ZIP alongside `pymysql` 1.2.4.

## 5. Non-Executing Invocation Permission Check (`DryRun`) — **PASS**
- **Command:** `aws lambda invoke --function-name evershop-aws-platform-rds-bootstrap --invocation-type DryRun --profile evershop-terraform --region ap-south-1 NUL`
- **Result:** `{"StatusCode": 204}` — IAM permits `evershop-deployer` to invoke the function without executing the handler.

## 6. Bootstrap Operation Plan (Not Yet Executed)
Inspecting `lambda/rds-bootstrap/handler.py` and `scripts/init-rds-app-user.sql`:
- **Users Created:**
  1. `'evershop_app'@'%'` — `IDENTIFIED WITH AWSAuthenticationPlugin AS 'RDS' REQUIRE SSL` — Grants: `SELECT, INSERT, UPDATE, DELETE ON evershop.*` (runtime DML-only).
  2. `'evershop_migrator'@'%'` — `IDENTIFIED WITH AWSAuthenticationPlugin AS 'RDS' REQUIRE SSL` — Grants: `SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, INDEX, REFERENCES, DROP ON evershop.*` (DDL+DML).
- **Idempotency:** Uses `CREATE USER IF NOT EXISTS` and additive `GRANT` statements followed by `FLUSH PRIVILEGES`; safe to re-run.
- **Error Handling & Redaction:** Returns `{"status": "error", "message": "..."}` on secret retrieval, JSON parsing, or PyMySQL connection errors; never logs or returns passwords/secrets.
- **Verification Output:** Queries `mysql.user` for `user, host, plugin, ssl_type` and returns `{"status": "ok", "action": "bootstrap", "users": [...]}`.

### Prepared PowerShell Command (DO NOT RUN WITHOUT EXPLICIT APPROVAL)
```powershell
aws lambda invoke `
  --function-name evershop-aws-platform-rds-bootstrap `
  --cli-binary-format raw-in-base64-out `
  --payload '{"action":"bootstrap"}' `
  --region ap-south-1 `
  --profile evershop-terraform `
  bootstrap-response.json
Get-Content bootstrap-response.json
```

## 7. Remaining Blockers
- **Stage 1 Bootstrap:** Awaiting explicit human approval to execute the prepared `aws lambda invoke` command above.
- **Stages 2–6:** Pending Stage 1 bootstrap completion, `@evershop/evershop` app integration + PostgreSQL 15 RDS approval (Stage 2), GitHub CodeConnections OAuth (Stage 2), and domain/ACM inputs (Stage 5).
