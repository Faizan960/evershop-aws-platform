# Free Plan Deployment Check (Revised)

| Service / Feature | Classification | Evidence / Notes |
| :--- | :--- | :--- |
| **VPC, Subnets, IGW, Security Groups** | ✅ Always Free | Existing; \$0.00/mo |
| **NAT Gateway (`nat-0c1e66b62bfb1e60f`)** | ✅ Existing | Reused; ~\$32.40/mo + data already incurring |
| **Public IPv4 (NAT EIP)** | ✅ Existing | ~\$3.60/mo already incurring |
| **RDS MySQL 8.4.13 (`db.t4g.micro`, Single-AZ)** | ✅ Existing | Multi-AZ **UNSUPPORTED**; not attempted |
| **ECS Control Plane** | ✅ Always Free | ECS orchestration layer; \$0.00 |
| **ECR** | ✅ Always Free (500 MB) | `scan_on_push` enabled; image lifecycle keeps ≤10 |
| **ALB** | ✅ Supported (billable) | ~\$16.20/mo + LCU |
| **EC2 ASG (`t3.micro`/`t3a.micro`, x86_64 only)** | ✅ Supported | `t4g.micro` (ARM64) excluded |
| **S3 Buckets (images, quarantine, maintenance, artifacts)** | ✅ Supported | Standard SSE-S3; versioning; lifecycle to Intelligent-Tiering → Glacier |
| **Lambda (Python 3.12) — VPC-attached bootstrap** | ✅ Supported | No public URL; invoked via CLI |
| **Lambda (Python 3.12) — image processor** | ✅ Supported | Function URL replaces S3 Object Lambda (unavailable) |
| **Regional AWS WAFv2 (ALB)** | ✅ Supported (billable) | ~\$7.00/mo (WebACL + 2 rules); CloudFront WAF **not claimed** |
| **CloudFront + OAC + CF Functions** | ✅ Supported | 1 TB/mo data transfer Always Free; CF Functions ~\$0.10/1M invocations |
| **CodeBuild + CodeDeploy** | ✅ Supported | 100 build-min/mo Always Free |
| **CodePipeline** | ✅ Supported (billable) | \$1.00/active pipeline/mo (1 pipeline → \$1.00/mo) |
| **SSM Parameter Store (Standard)** | ✅ Always Free | Standard params; \$0.00 |
| **Secrets Manager** | ✅ Existing | Master secret already managed; no new secrets created |
| **Multi-AZ RDS** | ❌ UNSUPPORTED | Not deployed; Single-AZ only |
| **S3 Object Lambda** | ❌ UNSUPPORTED (new customers) | Replaced by regional Lambda + Function URL |
| **Lambda@Edge** | ❌ UNSUPPORTED | Replaced by CloudFront Functions |
| **AWS Fault Injection Service** | ❌ UNSUPPORTED | Replaced by manual resilience-test.ps1 |
| **GuardDuty** | ❌ Not deployed | Not required; not enabled |
| **Glacier Deep Archive** | ❌ Not used | Lifecycle terminates at Glacier Flexible Retrieval |
| **Route 53 / ACM / CodeConnections** | ⚠️ USER INPUT REQUIRED | Domain + Console OAuth authorization needed |
| **Cross-region deployment** | ❌ None | All resources in `ap-south-1` only |
