# Evershop Commerce Application Integration Requirements

> **Status: NEEDS CORRECTION — Not deployed.**
> `application/evershop/src/server.js` is a **minimal health-check stub only**.
> It does **not** contain the Evershop commerce application.
> The ALB/ECS/CI-CD infrastructure is built to receive a real Evershop image, but the image itself must be integrated separately.

## Actual Evershop Source

**Package:** `@evershop/evershop` (Node.js, MIT-licensed)
**Repository:** https://github.com/evershopcommerce/evershop

## Required Integration Steps

### 1. Replace stub with real Evershop install
```
cd application/evershop
npm init evershop@latest .    # or git clone / npm install @evershop/evershop
```

### 2. Required environment variables (ECS task definition / SSM)
| Variable | Source | Notes |
|---|---|---|
| `DB_HOST` | SSM `/${project}/db/host` | Private RDS endpoint |
| `DB_PORT` | Hardcoded `3306` | |
| `DB_USER` | SSM `/${project}/db/user` → `evershop_app` | IAM auth user |
| `DB_DATABASE` | SSM `/${project}/db/name` → `evershop` | |
| `DB_USE_IAM_AUTH` | `true` | Custom connector flag |
| `EVERSHOP_SECRET_KEY` | SSM SecureString | Session signing key |
| `NODE_ENV` | `production` | |
| `PORT` | `3000` | Must match ALB TG health check |

### 3. Database driver compatibility
- Evershop uses `mysql2` driver by default.
- IAM auth requires dynamic token generation on each connection (use `authSwitchHandler` or a wrapper that calls `aws rds generate-db-auth-token` on pool creation).
- TLS: set `ssl: { ca: rdsCaBundle, rejectUnauthorized: true }` in `mysql2` connection options.

### 4. Migrations
- Evershop applies schema migrations on startup via its CLI (`evershop install` / `evershop start`).
- **For the lab:** Use `evershop_migrator` IAM user and a one-time ECS task (or the bootstrap Lambda extended with migration execution) before service goes live.

### 5. Dockerfile changes required
```dockerfile
FROM node:22-alpine AS base
WORKDIR /app
COPY package*.json ./
RUN npm ci --omit=dev
COPY . .
EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=5s CMD wget -qO- http://127.0.0.1:3000/health || exit 1
CMD ["node", "node_modules/.bin/evershop", "start"]
```

### 6. ALB / ECS separation
- The ALB, ECS cluster, CodePipeline, CodeDeploy, and Auto Scaling Group are all ready to receive a real Docker image.
- The health check path `/health` must be served by the actual Evershop application (verify or add a `/health` endpoint in the Evershop config).

## Infrastructure PASS / Commerce App NOT YET DEPLOYED
This distinction must be preserved in all reports.
