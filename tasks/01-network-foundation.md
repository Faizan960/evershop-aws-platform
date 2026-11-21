# Task 1 — network foundation

Terraform starter creates a VPC `10.20.0.0/16`, two public subnets, two private application subnets and two isolated database subnets across the first two available AZs in ap-south-1. It adds an Internet Gateway, one optional NAT Gateway, route tables and ALB/app/DB security groups.

From `infrastructure/terraform`:

```powershell
terraform fmt -recursive
terraform init
terraform validate
terraform plan -out=day1.tfplan
terraform show day1.tfplan
# Apply only after reviewing the plan
terraform apply day1.tfplan
```

The single NAT Gateway is a cost-saving lab choice and an AZ dependency. Database subnets have no default internet route.
