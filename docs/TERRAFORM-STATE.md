# Terraform remote state

The starter uses local state initially to avoid a circular backend dependency. Before team or long-lived use, create a dedicated S3 bucket with versioning, default encryption, all Block Public Access settings, Bucket owner enforced, and least-privilege access. Terraform >= 1.10 supports native S3 lockfiles.

Example backend:

```hcl
terraform {
  backend "s3" {
    bucket       = "REPLACE_WITH_UNIQUE_STATE_BUCKET"
    key          = "evershop-aws-platform/day1/terraform.tfstate"
    region       = "ap-south-1"
    encrypt      = true
    use_lockfile = true
  }
}
```

After adding the backend block, run `terraform init -migrate-state` and review the migration carefully. Never commit state or backend credentials.
