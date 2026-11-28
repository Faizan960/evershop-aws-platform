# Stage 1 RDS Bootstrap Execution Results

**Date:** 2026-11-28  
**Account / Region:** `861754177663` / `ap-south-1` (`evershop-terraform` profile)  
**Lambda Function:** `evershop-aws-platform-rds-bootstrap`  
**Status:** **PASS — Bootstrap succeeded (`status: "ok"`).**

---

## 1. Pre-Invocation Verification
- **AWS Identity:** `arn:aws:iam::861754177663:user/evershop-deployer` (Account `861754177663`).
- **Lambda State:** `Active` (`LastUpdateStatus: Successful`).

## 2. Execution & Non-Sensitive Lambda Response
Executed `aws lambda invoke --function-name evershop-aws-platform-rds-bootstrap --invocation-type RequestResponse` with `{"action":"bootstrap"}`:

```json
{
  "status": "ok",
  "action": "bootstrap",
  "users": [
    {
      "user": "evershop_app",
      "host": "%",
      "plugin": "AWSAuthenticationPlugin",
      "ssl_type": "ANY"
    },
    {
      "user": "evershop_migrator",
      "host": "%",
      "plugin": "AWSAuthenticationPlugin",
      "ssl_type": "ANY"
    }
  ]
}
```

- **No passwords or secret values were returned or logged.**

## 3. Database Users & Grants Summary
| User | Host | Authentication Plugin | SSL Requirement | Assigned Grants (`evershop.*`) |
| :--- | :--- | :--- | :--- | :--- |
| `evershop_app` | `%` | `AWSAuthenticationPlugin` | `REQUIRE SSL` (`ssl_type: ANY`) | `SELECT, INSERT, UPDATE, DELETE` (DML-only) |
| `evershop_migrator` | `%` | `AWSAuthenticationPlugin` | `REQUIRE SSL` (`ssl_type: ANY`) | `SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, INDEX, REFERENCES, DROP` (DDL+DML) |

## 4. Existing RDS Verification
- **Identifier:** `evershop-mysql-lab`
- **Status:** `available`
- **PubliclyAccessible:** `false`
- **IAMDatabaseAuthenticationEnabled:** `true`
