# EverShop Database Compatibility Assessment (Revised)

## Official EverShop Database Requirements

| Requirement | Detail |
|---|---|
| Engine | **PostgreSQL only** |
| Minimum version | PostgreSQL 13 |
| Recommended | PostgreSQL 15+ / 16+ |
| Port | 5432 |
| Required extension | `pg_trgm` (full-text search) |
| Encoding | UTF-8 |
| MySQL support | **Not supported — will not function** |
| DB_USER minimum privileges | `CREATE`, `ALTER`, `DROP`, `INSERT`, `UPDATE`, `DELETE` (DDL + DML) |
| Migration timing | **Automatic on every application startup** — not separable without app modification |
| Connection pooling | `node-postgres` (`pg`) internal pool via `@evershop/evershop/lib/postgres` |

## Existing MySQL Database (Preserved — Task 1 Only)

| Property | Value |
|---|---|
| Engine | MySQL 8.4.13 |
| Identifier | `evershop-mysql-lab` |
| Resource ID | `db-WIL4KHOCGGKUQS427WZISCQPXY` |
| Secret ARN | `arn:aws:secretsmanager:ap-south-1:861754177663:secret:rds!db-fa2ec776-463e-4af5-98dc-5fd82cafa975-RTCBUj` |
| IAM auth | Enabled — `evershop_app` via `AWSAuthenticationPlugin` (Task 1 only) |
| TLS | `require_secure_transport=1` |
| Purpose | **Task 1 Secure RDS assignment validation — not EverShop application** |

## Migration Privilege Analysis

EverShop migrations run via `Version-X.Y.Z.js` files inside each module's `migration/` directory. The framework applies pending migrations during the startup sequence before serving traffic. There is **no supported CLI flag or environment variable to skip or defer migrations** to a separate process.

| Approach | Supported? | Notes |
|---|---|---|
| DML-only `DB_USER` at startup | ❌ **No** — will crash with PostgreSQL permission error on first migration |
| Separate migrator user at startup, app user after | ❌ **No** — EverShop uses one `DB_USER` for the entire process |
| Single user with DDL+DML | ✅ **Yes** — only natively supported option |
| Custom fork to split migration/runtime users | ⚠️ Possible but requires application code changes — not in scope |

**Decision:** PostgreSQL `DB_USER` must have DDL+DML privileges. The MySQL Task 1 user separation (`evershop_app` DML-only, `evershop_migrator` DDL+DML) is **valid for MySQL IAM auth validation** but does not map to EverShop's application DB user model.

## IAM Authentication for PostgreSQL — Technical Options

### Option A: Custom IAM Token Pool (Supported, Complex)
`node-postgres` v8+ accepts an async `password` function in `Pool` configuration. The function is called on each new connection, allowing injection of a fresh 15-minute RDS IAM token.

```javascript
// Custom module: application/evershop/src/pg-iam-pool.js
const { Pool } = require('pg');
const { Signer } = require('@aws-sdk/rds-signer');

const signer = new Signer({
  region: process.env.AWS_REGION || 'ap-south-1',
  hostname: process.env.DB_HOST,
  port: parseInt(process.env.DB_PORT || '5432', 10),
  username: process.env.DB_USER,
});

const pool = new Pool({
  host: process.env.DB_HOST,
  port: parseInt(process.env.DB_PORT || '5432', 10),
  user: process.env.DB_USER,
  database: process.env.DB_NAME,
  ssl: { rejectUnauthorized: true, ca: process.env.RDS_CA_BUNDLE },
  password: () => signer.getAuthToken(), // Fresh token per connection
});

module.exports = pool;
```

**Requirements:** Override EverShop's internal pool initialization; requires testing; ECS task role needs `rds-db:connect`.

**Status:** Documented custom integration — requires explicit implementation and testing. Not currently deployed.

### Option B: Secrets Manager Password Injection (Recommended for Lab)
EverShop's `DB_PASSWORD` is supplied via ECS task definition `secrets` block from Secrets Manager. The password is static for the running task lifetime. Secrets Manager rotation takes effect on the next task restart.

```json
{
  "secrets": [{
    "name": "DB_PASSWORD",
    "valueFrom": "arn:aws:secretsmanager:ap-south-1:861754177663:secret:evershop-pg-password"
  }]
}
```

**Advantages:** No application modification; standard EverShop deployment pattern; rotation-compatible.

**Limitations:** Password static during task lifetime; not IAM token-based.

**Decision for lab:** **Option B** (Secrets Manager password). Option A is documented as the IAM authentication path if required.

## Compatibility Matrix

| Application Component | MySQL 8.4 | PostgreSQL 15 | Notes |
|---|---|---|---|
| Official `@evershop/evershop` | ❌ | ✅ Required | Assignment app database |
| Task 1 IAM auth validation | ✅ | — | MySQL IAM auth assignment |
| `evershop_app` MySQL user (Task 1) | ✅ DML-only runtime | — | Bootstrap Lambda creates this |
| `evershop_migrator` MySQL user (Task 1) | ✅ DDL+DML migration | — | Bootstrap Lambda creates this |
| EverShop app PostgreSQL `DB_USER` | — | ✅ DDL+DML required | Cannot be DML-only |
