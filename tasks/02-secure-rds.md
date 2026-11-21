# Task 2 — secure RDS

Create a private Multi-AZ MySQL DB subnet group across both isolated DB subnets. Set `PubliclyAccessible=false`, enable storage encryption, automated backups and point-in-time recovery, and require TLS using the RDS CA bundle. Permit TCP 3306 only from the application security group.

Enable IAM DB authentication. Grant the ECS task/instance role `rds-db:connect` for the specific DB user/resource ARN. Generate IAM auth tokens at connection time; they expire after 15 minutes and must never be stored as static passwords.

Use Secrets Manager for a separate admin/master credential and configure supported rotation. Do not confuse password rotation with IAM token generation. Validate PITR by checking latest restorable time; five-minute RPO is a data-loss objective, not a five-minute restore-time promise. Record restore duration separately.
