# Deployment Runbook

## Prerequisites
1. AWS CLI v2 configured with profile `evershop-terraform` (`ap-south-1`, account `861754177663`).
2. Terraform `>= 1.11.0` (`v1.17.2` verified).
3. Node.js `v22+` and Python `3.13+` for local app/lambda tests.

## Standard Terraform Workflow
```powershell
$env:AWS_PROFILE = "evershop-terraform"
cd infrastructure/terraform
terraform init
terraform fmt -check -recursive
terraform validate
terraform plan -out=tfplan
# Review plan and obtain explicit approval before:
# terraform apply tfplan
```

## Task 1: RDS IAM App User Setup
1. Connect to `evershop-mysql-lab` from an authorized VPC host (or bastion/ECS task) using `evershop_admin` over TLS.
2. Execute `scripts/init-rds-app-user.sql` to create `evershop_app` with `AWSAuthenticationPlugin` and `REQUIRE SSL`.
3. Verify connectivity using `scripts/verify-rds-iam.ps1` (generates temporary IAM token via `aws rds generate-db-auth-token`).

## Task 2: Application Build & CI/CD
1. Run `npm test` in `application/evershop` to verify health check and helper unit tests.
2. Push to `main` (or trigger CodePipeline) to build immutable Docker image tagged with `$CODEBUILD_RESOLVED_SOURCE_VERSION` (commit SHA) and deploy via CodeDeploy Blue/Green.

## Task 4: Resilience Testing
- Run `.\scripts\resilience-test.ps1 -AsgName <asg-name> -Mode TerminateInstance` to verify ASG self-healing.
- Run `.\scripts\resilience-test.ps1 -AsgName <asg-name> -Mode AzEvacuation -TargetAz ap-south-1a` to verify AZ evacuation.
