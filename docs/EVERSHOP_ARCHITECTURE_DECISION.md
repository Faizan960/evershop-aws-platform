# EverShop Architecture Decision

## Decision Date
2026-11-28

## Evidence from Repository Inspection

### Repository intent (confirmed from source files)

| Source | Evidence |
|---|---|
| `README.md` (root) | _"A guided infrastructure-as-code lab for deploying Evershop on AWS."_ Explicitly names the commerce application without specifying custom or official. |
| `application/evershop/README.md` | _"Select and pin an **Evershop release**. Confirm its supported Node version, package manager, build command, runtime port, health endpoint, persistent storage requirements and **database migration process** before creating the Dockerfile."_ — instructs integration of a released package. |
| `tasks/03-immutable-ecs-cicd.md` | _"Validate the selected Evershop release's build/test commands before writing a Dockerfile."_ — confirms an upstream release is to be selected. |
| `docs/ARCHITECTURE.md` | _"RDS MySQL runs Multi-AZ in isolated database subnets."_ — the architecture doc specifies MySQL. |
| `docs/COMPLETE-EXECUTION-PLAYBOOK.md` | _"Immutable Evershop container, ECR, ECS on EC2, ALB, SSM config, CodePipeline/CodeBuild and blue/green deployment."_ — the app is referred to as "Evershop", not a custom build. |
| `docs/SAFETY-AND-COST.md` | No application-specific database mentioned. |
| Git history | No application source code has ever been committed — only scaffold/stub files. |

### Official EverShop platform database requirement

**Source:** official EverShop documentation (evershop.io), confirmed December 2024.

| Requirement | Value |
|---|---|
| Database engine | **PostgreSQL only** |
| Minimum version | PostgreSQL 13 |
| Recommended version | PostgreSQL 15+ or 16+ |
| MySQL support | **None — not supported** |
| Required features | `pg_trgm` extension, UTF-8 encoding |
| Connection config | `DB_HOST`, `DB_PORT=5432`, `DB_USER`, `DB_PASSWORD`, `DB_SSLMODE=require` |

Official EverShop's internal query builders, type-safe data mappings, and migration system are built exclusively around PostgreSQL features. The `@evershop/evershop` npm package will not function with MySQL 8.4.

---

## Architecture Decision

### Finding
The repository intends to deploy the **official `@evershop/evershop` commerce platform** (Option A from the investigation prompt). The `application/evershop/README.md` explicitly instructs selecting and pinning an Evershop release.

### Conflict
The existing RDS database (`evershop-mysql-lab`, MySQL 8.4.13) is **incompatible** with the official EverShop application. EverShop requires PostgreSQL 13+.

### Decision: **Separate concerns — do not replace MySQL, do not force MySQL on EverShop**

The two are separate requirements of two separate tasks:

| Task | Purpose | Database |
|---|---|---|
| **Task 1 — Secure RDS** | AWS engineering assignment: IAM auth, TLS, rotation, PITR | **MySQL 8.4.13** (existing; preserved) |
| **Task 2 — Immutable ECS deployment** | Deploy the Evershop commerce application | **PostgreSQL 13+** (additional; not yet provisioned) |

### What this means in practice

1. **MySQL RDS (`evershop-mysql-lab`) is preserved** — it fulfils the Task 1 Secure RDS assignment requirements in full.
2. **The ECS service for Task 2** must run against a PostgreSQL database, not MySQL.
3. **A second RDS instance (`db.t4g.micro`, PostgreSQL 15, Single-AZ)** is needed for the EverShop application. This is a new billable resource requiring explicit approval before provisioning.
4. **The health-check stub** (`application/evershop/src/server.js`) must be replaced with the actual `@evershop/evershop` package. This is a **NEEDS CORRECTION** item.
5. **The bootstrap Lambda** (`lambda/rds-bootstrap/handler.py`) correctly targets MySQL for creating `evershop_app` and `evershop_migrator` — this is valid for Task 1 validation, not for the EverShop application.

---

## Recommended Architecture (Updated)

```
Route 53 → CloudFront + WAF → ALB → ECS on EC2 (private app subnets)
                                        │
                           ┌────────────┴──────────────────┐
                           │                               │
              RDS MySQL 8.4 (Task 1)         RDS PostgreSQL 15 (Task 2)
              evershop-mysql-lab              evershop-pg-lab (PENDING APPROVAL)
              IAM auth, TLS, rotation,        Password via Secrets Manager,
              PITR (existing, preserved)       TLS (sslmode=require)
```

---

## Additional Resources Required (Pending Approval)

| Resource | Spec | Estimated Monthly Cost | Status |
|---|---|---|---|
| RDS PostgreSQL 15 (`db.t4g.micro`, 20 GiB gp3, Single-AZ) | `ap-south-1` | ~\$12.41/mo + ~\$2.30/mo storage | **Approval required** |
| DB subnet group for PostgreSQL | Reuses existing isolated DB subnets | \$0.00 | Approved once RDS approved |
| DB security group port 5432 rule (or reuse `sg-038bd0adf2877c681`) | Existing DB SG update | \$0.00 | Approval required |
| Secrets Manager secret for PostgreSQL password | \$0.40/mo | \$0.40/mo | Approval required |
