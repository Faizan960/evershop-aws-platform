# Safety, security and cost

Before deployment, confirm account and region with `aws sts get-caller-identity`, use IAM Identity Center or an assumed role, enable MFA, set a budget, tag resources `Project=evershop-aws-platform`, and inspect every Terraform plan.

Never commit `.env`, credentials, private keys, `terraform.tfvars`, backend credentials, Terraform state, plan files, database dumps or customer data. Do not expose SSH, RDP or MySQL to `0.0.0.0/0`.

Cost drivers include NAT Gateway, Multi-AZ RDS, EC2/EBS, ALB, public IPv4, S3, CloudFront, WAF, Secrets Manager, CloudWatch, CodeBuild and data transfer. Delete lab resources after collecting evidence. CloudFront teardown can take time.
