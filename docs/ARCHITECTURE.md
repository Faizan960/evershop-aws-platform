# Architecture

Primary region: ap-south-1 (Mumbai). CloudFront ACM certificates and Lambda@Edge functions must be created in us-east-1.

Request path: Route 53 -> CloudFront + WAF -> ALB -> ECS on EC2 in private application subnets. CloudFront uses Origin Access Control for private S3 content. RDS MySQL runs Multi-AZ in isolated database subnets. ECS obtains runtime configuration from SSM Parameter Store and secrets from Secrets Manager; IAM DB authentication tokens are generated dynamically.

Terraform provisions the network foundation first. Subsequent workstreams add RDS, ECS/ECR/ALB, S3, Auto Scaling, DNS/TLS/WAF and CloudFront edge configuration. Keep Terraform state remote and encrypted for long-lived use.
