# EverShop Database Compatibility Assessment

## Official EverShop Database Requirements

| Requirement | Detail | Source |
|---|---|---|
| Engine | **PostgreSQL only** | evershop.io official docs |
| Minimum version | PostgreSQL 13 | evershop.io official docs |
| Recommended | PostgreSQL 15+ / 16+ | evershop.io official docs |
| Port | 5432 | evershop.io official docs |
| Required extension | `pg_trgm` (full-text search) | evershop.io official docs |
| Encoding | UTF-8 | evershop.io official docs |
| MySQL support | **Not supported — will not function** | evershop.io official docs |

## Existing Database: `evershop-mysql-lab`

| Property | Value |
|---|---|
| Engine | MySQL 8.4.13 |
| Identifier | `evershop-mysql-lab` |
| Resource ID | `db-WIL4KHOCGGKUQS427WZISCQPXY` |
| IAM auth | Enabled |
| TLS | `require_secure_transport=1` |
| Rotation | Enabled (7-day), Secrets Manager ARN: `arn:aws:secretsmanager:ap-south-1:861754177663:secret:rds!db-fa2ec776-463e-4af5-98dc-5fd82cafa975-RTCBUj` |
| PITR | Validated (4.25 min recovery-point freshness) |

## Compatibility Matrix

| Application | MySQL 8.4 | PostgreSQL 15 | Notes |
|---|---|---|---|
| Official `@evershop/evershop` | ❌ Incompatible | ✅ Required | Uses pg_trgm, Postgres-specific types |
| Task 1 IAM auth validation | ✅ Fully compatible | — | MySQL IAM auth is the assignment requirement |
| `evershop_app` user (Task 1) | ✅ Created via bootstrap Lambda | — | DML-only, `AWSAuthenticationPlugin`, TLS |
| `evershop_migrator` user (Task 1) | ✅ Created via bootstrap Lambda | — | DDL+DML, `AWSAuthenticationPlugin`, TLS |

## Impact on Task 2 (ECS Deployment)

The ECS service for Task 2 must connect to PostgreSQL. The following Task 2 components are **database-agnostic** and are correctly implemented for either engine:

- ALB, target groups, health checks ✅
- ECR repository with scan-on-push ✅
- ECS cluster, task definition, service ✅
- CodeBuild (image build + unit test) ✅
- CodeDeploy blue/green ✅
- Auto Scaling Group (Task 4) ✅
- S3, CloudFront, WAF (Tasks 3, 5, 6) ✅

The following must be corrected before Task 2 is functional:

| Item | Required Correction |
|---|---|
| Application source | Replace health-check stub with `@evershop/evershop` package |
| Database | Provision PostgreSQL 15 RDS (`db.t4g.micro`, Single-AZ, private) — **requires approval** |
| ECS env vars | `DB_PORT=5432`, `DB_SSLMODE=require` (not `DB_PORT=3306`) |
| Task definition | Remove MySQL-specific SSM parameter reference; use PostgreSQL connection vars |
| Migrations | Run `npm run setup` as a one-time ECS task (not in lifecycle hooks) using `evershop_migrator` equivalent |

## Task 1 vs Task 2 Database Separation (Correct Architecture)

```
Task 1 — Secure RDS (MySQL)               Task 2 — EverShop App (PostgreSQL)
─────────────────────────────────          ─────────────────────────────────────
evershop-mysql-lab (existing)              evershop-pg-lab (PENDING APPROVAL)
MySQL 8.4.13                               PostgreSQL 15, db.t4g.micro, Single-AZ
IAM auth (AWSAuthenticationPlugin)         Secrets Manager (password-based conn)
TLS: require_secure_transport=1            TLS: sslmode=require (pg RDS CA)
Rotation: 7-day, Secrets Manager           Rotation: configurable
PITR: validated                            PITR: standard 1-day retention
Used by: bootstrap Lambda (validation)     Used by: ECS evershop app container
```

> **MySQL RDS is not replaced.** It is the Task 1 engineering deliverable.
> **PostgreSQL RDS is additional infrastructure.** It requires explicit approval before provisioning.
