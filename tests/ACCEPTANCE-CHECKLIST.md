# Acceptance checklist

- [ ] AWS identity/account and region verified; budget configured.
- [ ] VPC has two AZs, public/app/isolated DB subnets and reviewed routes.
- [ ] RDS is Multi-AZ, private, encrypted, TLS-enforced, IAM-auth enabled and PITR tested.
- [ ] ECS service runs immutable ECR image behind ALB; CI tests, scans, deployment and rollback verified.
- [ ] S3 bucket is private, encrypted, owner-enforced; presigned transfer and CloudFront OAC tested.
- [ ] Lifecycle, Inventory and malware quarantine/scan workflow tested.
- [ ] Mixed On-Demand/Spot scaling and lifecycle hooks tested.
- [ ] Instance termination and controlled AZ failure recovery evidence captured.
- [ ] Route 53, regional/global ACM certificates, HTTPS/HSTS and WAF verified.
- [ ] Static maintenance failover behavior and DNS caching limitations documented.
- [ ] CloudFront OAC, Lambda@Edge, signed access and cache hit ratio verified.
- [ ] Cleanup plan reviewed; no secrets/state/plan files committed.
