# Evershop AWS Platform — Six-Task Implementation Lab

A guided infrastructure-as-code lab for deploying Evershop on AWS. Primary region: `ap-south-1` (Mumbai). CloudFront ACM certificates and Lambda@Edge functions use `us-east-1` where required.

> **Scope:** This repository is a starter scaffold and runbook, not a claim that all infrastructure is already implemented or production-certified. Terraform currently provisions the Day 1 VPC foundation. Remaining workstreams are implementation guides. A one-day sprint can produce a demonstrable MVP, but production-grade validation of all six tasks is not guaranteed.

## Full execution guide

**Start here:** [Complete execution playbook](docs/COMPLETE-EXECUTION-PLAYBOOK.md). It contains the ordered PowerShell/AWS Console/CLI workflows, configuration decisions, verification steps, acceptance criteria and cleanup guidance for all six tasks.

## Workstreams
1. Secure private Multi-AZ RDS MySQL, IAM DB authentication, TLS, Secrets Manager admin credential rotation and PITR validation.
2. Immutable Evershop container, ECR, ECS on EC2, ALB, SSM config, CodePipeline/CodeBuild and blue/green deployment.
3. Private S3 product images, owner enforcement, encryption, presigned transfers, CloudFront OAC, lifecycle, Inventory and malware scanning.
4. Mixed On-Demand/Spot Auto Scaling, lifecycle hooks, CPU/request scaling and controlled resilience tests.
5. Route 53, ACM, HTTPS/HSTS, DNS failover maintenance site and WAF managed rules.
6. CloudFront private origin, Lambda@Edge, signed URLs, query filtering and cache metrics.

## Prerequisites (Windows PowerShell)
Install AWS CLI v2, Terraform >= 1.10, Git, GitHub CLI, Docker Desktop and Node.js LTS. Use IAM Identity Center or an assumed role, not root access keys.

```powershell
aws configure list-profiles
aws sso login --profile YOUR_PROFILE
$env:AWS_PROFILE = "YOUR_PROFILE"
aws sts get-caller-identity
aws --version
terraform version
git --version
docker version
```

Read `docs/SAFETY-AND-COST.md`, then complete tasks 00 through 06 in order. Record evidence in `tests/ACCEPTANCE-CHECKLIST.md`.

## Terraform Day 1
From `infrastructure/terraform`:

```powershell
terraform fmt -recursive
terraform init
terraform validate
terraform plan -out=day1.tfplan
terraform show day1.tfplan
# Only after reviewing the plan:
terraform apply day1.tfplan
```

The starter creates a VPC, two public subnets, two private app subnets, two isolated DB subnets, IGW, optional single NAT Gateway, route tables and security groups. Local state is used initially; see `docs/TERRAFORM-STATE.md` before long-lived/team use.

## Important technical constraints
- RDS IAM auth tokens expire after 15 minutes; generate at connection time. Secrets Manager rotation is for a separate admin/master credential.
- Five-minute RPO is a data-loss objective, not a five-minute restore-time promise.
- Route 53 failover changes DNS answers, not HTTP redirects; resolver caching affects convergence.
- S3 Object Lambda is not generally available to new customers; use a supported image-processing origin/service behind CloudFront.
- Lambda@Edge functions are created in us-east-1 and published as numbered versions.
- One NAT Gateway is a lab cost-saving choice and a single-AZ dependency.

## Safety
Never commit `.env`, credentials, private keys, `terraform.tfvars`, Terraform state, plan files or database dumps. Inspect every plan. Do not expose SSH/RDP/MySQL to the public internet. Review `docs/SAFETY-AND-COST.md` and clean up lab resources when finished.
