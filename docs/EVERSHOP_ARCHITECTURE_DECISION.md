# EverShop Architecture Decision (Revised)

## Decision Date
2026-11-28 (revised after EverShop documentation verification)

## 1. Application Identity — Confirmed
The repository intends the **official `@evershop/evershop` commerce platform**. Evidence from `application/evershop/README.md`: *"Select and pin an Evershop release…"* and `tasks/03-immutable-ecs-cicd.md`: *"Validate the selected Evershop release's build/test commands before writing a Dockerfile."*

## 2. Database Architecture — Two-Database Design (MySQL preserved)

| Task | Database | Purpose |
|---|---|---|
| **Task 1 — Secure RDS** | MySQL 8.4.13 `evershop-mysql-lab` (existing, preserved) | IAM auth, TLS, rotation, PITR assignment |
| **Task 2 — EverShop App** | PostgreSQL 15 `evershop-pg-lab` (pending approval) | Official EverShop application database |

**MySQL RDS is not replaced.** The two databases serve separate assignment objectives.

## 3. ECS Compute Sizing Correction

**EverShop minimum requirements (official docs):** 2 CPU cores, 2 GB RAM.

| Instance | vCPU | RAM | ECS Agent (~150 MB) + OS (~300 MB) headroom | Verdict |
|---|---|---|---|---|
| `t3.micro` | 1 | 1 GiB | **Fails minimum CPU and RAM** | ❌ Removed |
| `t3a.micro` | 1 | 1 GiB | **Fails minimum CPU and RAM** | ❌ Removed |
| `t3.small` | 2 | 2 GiB | Meets minimum; ~1.55 GiB available to container | ⚠️ Tight (Spot fallback only) |
| **`t3.medium`** | 2 | 4 GiB | Meets minimum; ~3.55 GiB available to container | ✅ **Selected (On-Demand primary)** |

**Updated `modules/autoscaling/main.tf`:**
- Launch template: `t3.medium` (primary, On-Demand)
- Mixed instances overrides: `t3.medium` + `t3.small` (Spot fallback only)
- `ECS_RESERVED_MEMORY=256` added to `ecs.config` to prevent task scheduler from over-committing

## 4. Migration Privilege Conflict — Documented (No Silent Override)

**Official EverShop documentation (verified):** Migrations run **automatically on every application startup**. The `DB_USER` variable must have `CREATE`, `ALTER`, `DROP`, `INSERT`, `UPDATE`, `DELETE` privileges. There is no supported configuration to run migrations separately from the normal process.

**Impact on the evershop_app / evershop_migrator separation:**

| Scenario | Assessment |
|---|---|
| DML-only `evershop_app` for all processes | ❌ **Will fail at startup** — migrations require DDL |
| `evershop_migrator` for migrations, `evershop_app` for runtime | ❌ **Not natively supported** — EverShop does not accept two DB users |
| Single user with CREATE/ALTER/DROP for `DB_USER` | ✅ **Only natively supported option** — documented risk |
| Custom EverShop fork to separate migration phase | ⚠️ **Supported but requires application modification** — out of scope for lab |

**Decision:** For the PostgreSQL EverShop application, a **single PostgreSQL user with DDL+DML privileges** is the only natively supported configuration. This is documented as a privilege-escalation risk and will not be silently granted.

The MySQL `evershop_app` (DML-only) and `evershop_migrator` (DDL+DML) separation in `init-rds-app-user.sql` **remains valid for Task 1** (IAM auth validation against MySQL, not the EverShop app).

**Recommended PostgreSQL user for EverShop app:**
```sql
-- PostgreSQL (evershop-pg-lab) — PENDING APPROVAL before provisioning
CREATE USER evershop_app WITH PASSWORD 'managed-by-secrets-manager';
GRANT ALL PRIVILEGES ON DATABASE evershop TO evershop_app;
-- After schema creation:
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO evershop_app;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO evershop_app;
```

## 5. IAM Authentication Architecture — Comparison

### Option A: PostgreSQL RDS IAM Authentication (Custom Connector)
EverShop uses `node-postgres` (`pg`) with an internal pool at `@evershop/evershop/lib/postgres`. The `pg.Pool` constructor accepts an async `password` function that is called on every new connection — enabling dynamic token injection.

**Implementation:** A custom EverShop module wraps the pool initialization with `@aws-sdk/rds-signer.Signer.getAuthToken()`. This generates a fresh 15-minute token per connection. The ECS task role gets `rds-db:connect` for the PostgreSQL IAM user.

**Complexity:** High — requires forking/patching EverShop's internal postgres module.

### Option B: Secrets Manager Managed Password (Recommended for Lab)
EverShop's standard `DB_PASSWORD` env var is populated from Secrets Manager at ECS task startup via ECS Secrets injection (`valueFrom` in task definition). Rotation is handled by Secrets Manager + a Lambda rotation function. The ECS container receives a fresh secret value on each task launch.

**Limitation:** The password is static for the lifetime of a running task. Rotation takes effect on the next task restart. This is the standard, documented EverShop deployment pattern.

**Decision: Option B (Secrets Manager password) for the lab PostgreSQL database.** Option A (IAM auth) is documented as a supported-but-complex custom integration path.

The MySQL RDS Task 1 database continues to use IAM authentication (`AWSAuthenticationPlugin`) as required by the assignment.

## 6. CodePipeline Status
`aws_codepipeline.app` **exists in `modules/cicd/main.tf`** with a `count = var.codestar_connection_arn != "" ? 1 : 0` guard. It does **not** appear in the saved Stage 2 plan because that plan was generated before the CodePipeline code was added. A fresh Stage 2 plan (generated after Stage 1 apply) will include CodePipeline **if and only if** `codestar_connection_arn` is provided.
