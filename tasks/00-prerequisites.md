# Task 0 — prerequisites

Install AWS CLI v2, Terraform >= 1.10, Git, GitHub CLI, Docker Desktop and Node.js LTS on Windows. Use an IAM Identity Center profile or assumed role; do not use root access keys.

```powershell
aws --version
terraform version
git --version
gh --version
docker version
aws configure list-profiles
aws sso login --profile YOUR_PROFILE
$env:AWS_PROFILE = "YOUR_PROFILE"
aws sts get-caller-identity
```

Confirm the account, region, permissions and budget before provisioning. Target region: ap-south-1. CloudFront certificates and Lambda@Edge use us-east-1.
