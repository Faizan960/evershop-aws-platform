terraform {
  required_version = ">= 1.11.0"

  backend "s3" {
    bucket       = "evershop-aws-platform-tfstate-861754177663-20261128"
    key          = "evershop/lab/terraform.tfstate"
    region       = "ap-south-1"
    encrypt      = true
    use_lockfile = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}
