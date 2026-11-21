# Task 6 — DNS, TLS, WAF and CloudFront edge

Use Route 53 for DNS. Request the CloudFront ACM certificate in us-east-1 and the ALB certificate in ap-south-1. Enforce HTTPS, redirect HTTP to HTTPS, and add HSTS only after validating all required hostnames/subdomains.

Attach AWS WAF managed rule groups to CloudFront and, where required, ALB. Configure Route 53 failover to a static maintenance site; DNS failover changes DNS answers, not HTTP responses, and resolver caching means it is not instantaneous.

Use CloudFront OAC for private S3 origins. Lambda@Edge functions must be created in us-east-1 and published as numbered versions before association. Implement cache headers and query filtering carefully; use signed URLs/cookies for restricted content. Measure cache hit ratio from CloudFront metrics/logs across regions.
