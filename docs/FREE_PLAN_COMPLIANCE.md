# AWS Free Account Plan Compliance

## Account Constraints
- **Account ID:** `861754177663`
- **Plan:** AWS Free Account Plan (never upgrade to Paid plan, never activate paid support, never use Root credentials).
- **Region:** `ap-south-1` (Mumbai).

## Service & Feature Deviations

| Feature / Requirement | Free Plan Status | Implemented Alternative | Impact / Limitation |
| :--- | :--- | :--- | :--- |
| **Multi-AZ RDS** | Prohibited / Not used | Single-AZ `db.t4g.micro` (`evershop-mysql-lab`) | No automatic Multi-AZ failover; RTO depends on PITR / snapshot restore. |
| **S3 Object Lambda** | Unavailable for new customers | Regional Lambda image-transformation endpoint (`lambda/image-processor`) | Invoked via API/Function URL or CloudFront origin rather than inline S3 GET. |
| **AWS Fault Injection Service (FIS)** | Unavailable on Free plan | Manual, controlled PowerShell resilience scripts (`scripts/resilience-test.ps1`) | Tests ASG instance replacement and AZ evacuation safely without FIS. |
| **Lambda@Edge** | Unavailable on Free plan | CloudFront Functions + Regional Lambda (`ap-south-1`) | CloudFront Functions handle lightweight viewer request/response headers & filtering; heavy compute runs regionally. |
| **CloudFront WAF** | Account-dependent / `us-east-1` scope | Regional AWS WAFv2 on ALB (`ap-south-1`); CloudFront WAF gated behind `enable_cloudfront_waf` flag | ALB is protected by Regional WAFv2; CloudFront WAF is not claimed unless verified and enabled. |
| **NAT Gateway** | 1 existing (`nat-0c1e66b62bfb1e60f`) | Reused existing NAT Gateway; no second NAT Gateway created | Single-AZ NAT Gateway; avoids extra ~$32/mo + data processing charges. |
