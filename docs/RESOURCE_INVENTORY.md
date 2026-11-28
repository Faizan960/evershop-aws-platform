# Resource Inventory (62 Proposed Resources)

## Existing Preserved Resources (27 in State)
- VPC (`vpc-06ec3a42709dcc045`), IGW (`igw-0b1bee8bc5b22a278`), 6 Subnets, 3 Route Tables + 6 Associations, 1 NAT Gateway (`nat-0c1e66b62bfb1e60f`) + 1 EIP, 3 Security Groups, RDS `evershop-mysql-lab` + Parameter Group + Subnet Group, IAM Policy `evershop-aws-platform-rds-connect`.

## Proposed New Resources by Stage (Total: 62 to add, 0 to change, 0 to destroy)
- **Stage 1 (`module.database_iam` — 11 resources):** 3 IAM Roles (`ecs_task_execution`, `ecs_app`, `ecs_instance`), 4 IAM Role Policy Attachments, 1 Instance Profile, 3 SSM Parameters (`/db/host`, `/db/name`, `/db/user`).
- **Stage 2 (`module.alb`, `module.ecr_ecs`, `module.cicd` — 20 resources):**
  - `alb` (4): ALB, Blue TG, Green TG, HTTP Listener.
  - `ecr_ecs` (5): ECR Repo, ECR Lifecycle Policy, ECS Cluster, CloudWatch Log Group, ECS Task Definition, ECS Service (6 total — note: 6 in `ecr_ecs`).
  - `cicd` (10): S3 Artifacts Bucket + Public Access Block, CodeBuild Role + Policy + Project, CodeDeploy Role + Policy Attachment + App + Deployment Group.
- **Stage 3 (`module.s3_images` — 16 resources):** Images S3 Bucket + Ownership + Public Access Block + Versioning + SSE + Lifecycle + Inventory + Notification; Quarantine S3 Bucket + Public Access Block; Lambda IAM Role + Basic Policy + S3 Policy; 2 Lambda Functions (`malware_scanner`, `image_processor`) + Function URL + S3 Invoke Permission.
- **Stage 4 (`module.autoscaling` — 4 resources):** Launch Template, Auto Scaling Group, CPU Target Tracking Policy, ALB Request Count Target Tracking Policy.
- **Stage 5 (`module.dns_waf` — 5 resources):** Regional WAFv2 WebACL, WebACL ALB Association, Maintenance S3 Bucket + Website Config + `index.html` Object. (Route 53 Zone & ACM Cert skipped when `domain_name == ""`).
- **Stage 6 (`module.cloudfront` — 6 resources):** CloudFront OAC, 2 CloudFront Functions (`viewer_request`, `viewer_response`), Cache Policy, CloudFront Distribution, S3 Bucket Policy for OAC.
