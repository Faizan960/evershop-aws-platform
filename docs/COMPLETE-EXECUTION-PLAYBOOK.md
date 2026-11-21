# Complete execution playbook — Evershop on AWS

This is the operator's runbook for the six project workstreams. Follow the order below. Commands are PowerShell examples; replace every ALL_CAPS placeholder before execution. Never paste real passwords, access keys, tokens or private keys into source control or command history.

## Important scope and safety

This repository is a guided starter, not a prebuilt production platform. Terraform currently provisions the Day 1 network foundation only. RDS, ECS, S3, Auto Scaling, DNS, WAF and CloudFront still need to be configured by following this playbook and the linked task pages. A single-day exercise is suitable for a demonstrable lab MVP, not a guarantee of production-grade validation of every advanced requirement.

Before each apply/create action: verify AWS identity, region, resource name, estimated cost and intended deletion path. Use a dedicated lab account and IAM Identity Center/assumed role. Do not use root credentials. Do not expose SSH, RDP, MySQL or application instances directly to the internet.

## Workstation setup and AWS authentication

Install AWS CLI v2, Terraform >= 1.10, Git, GitHub CLI, Docker Desktop and Node.js LTS. In PowerShell:

~~~powershell
aws --version
terraform version
git --version
docker version
node --version
npm --version
aws configure list-profiles
~~~

Clone the repository:

~~~powershell
git clone https://github.com/Faizan960/evershop-aws-platform.git
cd evershop-aws-platform
~~~

Configure SSO if your organization has not already supplied a profile:

~~~powershell
aws configure sso --profile evershop-lab
aws sso login --profile evershop-lab
$env:AWS_PROFILE = "evershop-lab"
$env:AWS_REGION = "ap-south-1"
aws sts get-caller-identity
~~~

Stop if the account/role is not the intended lab identity. Configure a monthly AWS Budget and email alerts in Billing → Budgets. Budgets alert; they do not cap spend. NAT Gateway, RDS Multi-AZ, EC2/EBS, ALB, public IPv4, WAF, CloudFront, Secrets Manager, CloudWatch and transfer can all cost money.

Main workload region is ap-south-1 (Mumbai). CloudFront ACM certificates and Lambda@Edge functions must be created in us-east-1. The ALB certificate belongs in ap-south-1.

---

# Task 1 — Network foundation

## Target topology

Use VPC CIDR 10.20.0.0/16 across two available AZs:

| Tier | AZ A | AZ B | Route |
|---|---|---|---|
| Public ALB | 10.20.0.0/24 | 10.20.1.0/24 | Internet Gateway |
| Private app | 10.20.10.0/24 | 10.20.11.0/24 | NAT or VPC endpoints |
| Isolated DB | 10.20.20.0/24 | 10.20.21.0/24 | No default internet route |

Check that the CIDR does not overlap with VPN, office or other VPC networks.

## Terraform deployment

The starter under infrastructure/terraform creates the VPC, six subnets, IGW, optional single NAT Gateway, route tables and ALB/app/DB security groups.

~~~powershell
Set-Location infrastructure/terraform
Copy-Item terraform.tfvars.example terraform.tfvars
terraform fmt -recursive
terraform init
terraform validate
terraform plan -out=day1.tfplan
terraform show day1.tfplan
~~~

Review the plan. Confirm region ap-south-1, CIDRs, six subnets and whether NAT is enabled. A single NAT Gateway is a cost-saving lab choice and an AZ dependency. Do not apply if the plan contains unexpected resources.

~~~powershell
terraform apply day1.tfplan
terraform output
$vpcId = terraform output -raw vpc_id
~~~

## Console verification

Open VPC Console:
1. Your VPCs: confirm the VPC and DNS hostnames/support.
2. Subnets: confirm six subnets in two AZs; public subnets map public IPs, app/DB do not.
3. Internet Gateways: confirm attachment to this VPC.
4. NAT Gateways: confirm available state if enabled.
5. Route Tables: public route points to IGW; app route uses NAT if enabled; DB route table has no 0.0.0.0/0 route.
6. Security Groups: ALB accepts 80/443; app accepts app port 3000 only from ALB SG; DB accepts 3306 only from app SG.

CLI checks:

~~~powershell
aws ec2 describe-subnets --filters "Name=vpc-id,Values=$vpcId" --region ap-south-1 --query "Subnets[*].[SubnetId,AvailabilityZone,CidrBlock,MapPublicIpOnLaunch]" --output table
aws ec2 describe-route-tables --filters "Name=vpc-id,Values=$vpcId" --region ap-south-1
aws ec2 describe-security-groups --filters "Name=vpc-id,Values=$vpcId" --region ap-south-1
~~~

If NAT is disabled, private instances may not reach external package registries or AWS APIs unless you create suitable VPC endpoints. Common endpoints include S3, ECR API, ECR Docker, CloudWatch Logs, SSM and Secrets Manager. Production designs generally use NAT per AZ or endpoint-based egress rather than relying on one NAT in one AZ.

Acceptance: two AZs, three subnet tiers, correct routes, no public DB route, no public SSH/RDP/MySQL ingress.

---

# Task 2 — Secure Multi-AZ RDS MySQL

## Create subnet group and TLS parameter group

Use both isolated DB subnets from Task 1. In RDS Console → Subnet groups → Create DB subnet group, select the project VPC and two DB subnets in different AZs.

CLI pattern:

~~~powershell
aws rds create-db-subnet-group --db-subnet-group-name evershop-db-subnets --db-subnet-group-description "Private isolated Evershop DB subnets" --subnet-ids SUBNET_A SUBNET_B --region ap-south-1
~~~

Create a custom DB parameter group matching the selected MySQL engine family. If supported by that engine version, set require_secure_transport=ON. Do not assume mysql8.0 is correct for every engine version; check the exact parameter family.

~~~powershell
aws rds create-db-parameter-group --db-parameter-group-name evershop-mysql-tls --db-parameter-group-family mysql8.0 --description "Require TLS for Evershop MySQL" --region ap-south-1
aws rds modify-db-parameter-group --db-parameter-group-name evershop-mysql-tls --parameters "ParameterName=require_secure_transport,ParameterValue=ON,ApplyMethod=pending-reboot" --region ap-south-1
~~~

## Create the database

RDS Console → Databases → Create database:
1. Engine MySQL; select a supported version and instance class.
2. Identifier evershop-mysql.
3. Choose a secure master credential and store it in Secrets Manager. Never commit it or put it in scripts.
4. Enable storage encryption.
5. Select the project VPC and DB subnet group.
6. Public access: No.
7. Attach only the DB security group from Task 1.
8. Enable Multi-AZ.
9. Enable IAM database authentication.
10. Enable automated backups with suitable retention and PITR.
11. Enable deletion protection for persistent environments; for disposable lab instances document how to disable it before cleanup.
12. Wait until status Available.

The AWS CLI equivalent requires a master password. Supply it through a secure approved mechanism; do not paste a literal password into PowerShell history. The following is only a configuration pattern, not a complete command ready to execute:

~~~powershell
aws rds create-db-instance --db-instance-identifier evershop-mysql --engine mysql --db-instance-class DB_INSTANCE_CLASS --allocated-storage 20 --storage-encrypted --multi-az --no-publicly-accessible --db-subnet-group-name evershop-db-subnets --vpc-security-group-ids DB_SECURITY_GROUP_ID --db-parameter-group-name evershop-mysql-tls --enable-iam-database-authentication --backup-retention-period 7 --master-username MASTER_USER --master-user-password SECURELY_SUPPLIED_PASSWORD --region ap-south-1
~~~

## IAM database authentication

Connect administratively using TLS and create a dedicated application DB user:

~~~sql
CREATE USER 'evershop_app' IDENTIFIED WITH AWSAuthenticationPlugin AS 'RDS';
GRANT SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, INDEX ON evershop.* TO 'evershop_app';
~~~

Grant the ECS task role permission rds-db:connect for only this DB resource ID and DB username. Resource ARN format:

~~~text
arn:aws:rds-db:ap-south-1:ACCOUNT_ID:dbuser:DB_RESOURCE_ID/evershop_app
~~~

Generate a fresh auth token dynamically from the task's IAM role at connection time:

~~~powershell
aws rds generate-db-auth-token --hostname YOUR_RDS_ENDPOINT --port 3306 --region ap-south-1 --username evershop_app
~~~

IAM auth tokens expire after 15 minutes. They are not static passwords and should not be saved in Secrets Manager. The app must generate a token when creating/recreating a DB connection and use TLS with the current AWS RDS CA certificate. Configure the MySQL driver to use the appropriate CA and verify server identity.

## Secrets Manager and rotation

Use Secrets Manager for a separate master/admin password. Configure the supported RDS rotation workflow and least-privilege rotation role. Test rotation in a disposable environment and verify the application uses its dedicated IAM-auth DB user, not the master account.

Do not confuse:
- Secrets Manager rotation: changes a managed database password.
- IAM DB auth: generates short-lived authentication tokens dynamically.

## Verification and PITR

~~~powershell
aws rds describe-db-instances --db-instance-identifier evershop-mysql --region ap-south-1 --query "DBInstances[0].[DBInstanceStatus,MultiAZ,PubliclyAccessible,StorageEncrypted,Endpoint.Address,DbiResourceId,LatestRestorableTime]" --output table
~~~

Expected: Available, MultiAZ true, PubliclyAccessible false, StorageEncrypted true. Confirm DB subnet group lists both isolated DB subnets. From an app-tier test instance, connect using TLS and IAM auth. An internet-hosted client should not be able to connect.

PITR exercise:
1. Insert a timestamped test record.
2. Record LatestRestorableTime from RDS.
3. In a disposable test, choose RDS → Databases → Actions → Restore to point in time.
4. Restore to a new DB identifier; do not overwrite source.
5. Verify the test record state at the selected recovery time.
6. Record observed time lag and total restore duration.

Five-minute RPO is a maximum acceptable data-loss window; it is not a five-minute restore-time guarantee. Measure RPO and RTO separately.

Acceptance: Multi-AZ, encrypted, private, TLS required, IAM auth tested, admin secret rotation tested, PITR restore to a new instance demonstrated.

---

# Task 3 — Evershop container, ECR, ECS on EC2 and CI/CD

## Validate Evershop first

Pin a release/tag and inspect the upstream documentation, package manifest and lockfile. Record Node version, package manager, build/test commands, runtime port, health route, environment variables, DB migration process and image-storage requirements. Do not invent a Dockerfile based on assumptions. Build only after the application runs and passes tests locally.

Create an env example containing variable names and dummy values only. Never commit a real .env file.

## Container and ECR

Write a multi-stage Dockerfile based on the validated upstream runtime. Pin the base image, run as non-root, copy only runtime artifacts, expose the actual app port and do not embed credentials.

~~~powershell
docker build -t evershop:local .
docker run --rm -p 3000:3000 --env-file .env.local evershop:local
~~~

Adjust port and startup commands to match the pinned Evershop release.

Create a private ECR repository with scan-on-push:

~~~powershell
aws ecr create-repository --repository-name evershop --image-scanning-configuration scanOnPush=true --region ap-south-1
$account = aws sts get-caller-identity --query Account --output text
$registry = "$account.dkr.ecr.ap-south-1.amazonaws.com"
aws ecr get-login-password --region ap-south-1 | docker login --username AWS --password-stdin $registry
$sha = git rev-parse --short HEAD
docker build -t "evershop:$sha" .
docker tag "evershop:$sha" "$registry/evershop:$sha"
docker push "$registry/evershop:$sha"
~~~

Deploy the immutable commit-SHA tag, not mutable latest. Add an ECR lifecycle policy that retains deployed versions.

## ECS EC2 capacity

In ECS Console → Clusters, create a cluster with EC2 capacity. Create a launch template using a supported ECS-optimized AMI. Attach the ECS container-instance role/instance profile and SSM permissions. Put instances in both private app subnets with no public IP. User data must configure the ECS agent to join the intended cluster.

If there is no NAT, create required VPC endpoints so EC2 can pull from ECR and send logs. Include ECR API, ECR Docker, S3, CloudWatch Logs and SSM endpoints as appropriate. Confirm EC2 instances register as ECS container instances.

## ALB and service

Create an internet-facing Application Load Balancer in both public subnets. Create a target group with the app's actual container port and health path. ALB SG accepts 80/443; app SG accepts only the target port from ALB SG.

Create a task definition:
- ECR image pinned to commit-SHA tag
- CPU/memory sized for the selected instance
- actual container port
- CloudWatch Logs driver
- execution role for ECR pull/logs
- task role for app access
- SSM Parameter Store references for ordinary config
- Secrets Manager references for secrets
- rds-db:connect permission if using IAM DB auth

Create an ECS service with desired count >=2, private subnets in both AZs, ALB target group attachment and deployment circuit breaker/rollback where supported.

## CodeBuild and CodePipeline

Create a least-privilege CodeBuild role and project. Build pipeline stages:
1. Source checkout.
2. Dependency install from lockfile.
3. Lint and unit tests.
4. Container build.
5. Image scan.
6. Push immutable SHA tag to ECR.
7. Publish image definition/artifact for deploy.

Create CodePipeline with source, build/test and deploy stages. Use supported ECS blue/green deployment integration (for example CodeDeploy ECS blue/green) or ECS native blue/green. A normal rolling ECS deployment is not the same as blue/green.

Run schema migrations as a controlled one-time deployment job, with backup and rollback planning. Never run migrations on every task startup.

## Test and troubleshoot

Deploy known-good image, then a deliberately failing image in the lab. Verify green target group becomes healthy before traffic shifts, ALB health passes, traffic shift occurs, and rollback restores the known-good revision.

If task stops, inspect ECS stopped reason and CloudWatch logs. If image pull fails, check image URI/tag, task execution role, NAT/endpoints. If ALB returns 503, inspect target health, port mapping, health route and SG rules.

Acceptance: image in ECR, two-AZ ECS capacity, ALB healthy targets, SSM/Secrets Manager runtime config, automated tests/build/scan, blue/green deployment and rollback evidence.

---

# Task 4 — S3 product images, presigned URLs, lifecycle, inventory and malware scanning

## Create a private bucket

Choose a globally unique name. In S3 Console → Create bucket:
- ap-south-1
- Object Ownership: Bucket owner enforced
- Block all public access: enabled
- default encryption SSE-S3 or SSE-KMS
- versioning enabled if rollback is required

CLI pattern:

~~~powershell
$bucket = "evershop-product-images-REPLACE-WITH-UNIQUE-SUFFIX"
aws s3api create-bucket --bucket $bucket --region ap-south-1 --create-bucket-configuration LocationConstraint=ap-south-1
aws s3api put-public-access-block --bucket $bucket --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
aws s3api put-bucket-ownership-controls --bucket $bucket --ownership-controls Rules=[{ObjectOwnership=BucketOwnerEnforced}]
aws s3api put-bucket-encryption --bucket $bucket --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
aws s3api put-bucket-versioning --bucket $bucket --versioning-configuration Status=Enabled
~~~

Never add a public-read ACL or policy.

## Upload design and presigned URLs

Use separate prefixes: incoming/ (untrusted), quarantine/ (not approved or flagged), clean/ (approved and served). Backend generates random object keys and short-lived presigned URLs. Validate size, file signature, allowed image formats and content type server-side. Do not trust a browser-supplied MIME type.

For a temporary download URL:

~~~powershell
aws s3 presign "s3://$bucket/clean/example.jpg" --expires-in 300 --region ap-south-1
~~~

For upload, generate a presigned PUT URL in the backend using AWS SDK. The backend role should have PutObject permission only for the intended incoming prefix. Never ship AWS access keys to the browser. Enforce short expiration and sign expected content type/checksum when supported by the SDK.

## CloudFront OAC

Create a CloudFront distribution with the S3 REST endpoint as origin, not S3 website endpoint. Create Origin Access Control, use SigV4 signing, and update the bucket policy to allow s3:GetObject only from the specific CloudFront distribution ARN. Keep S3 Block Public Access on.

Test anonymous S3 request fails and CloudFront request succeeds. Do not grant all CloudFront distributions access.

## Lifecycle and Inventory

In S3 → Management → Lifecycle rules:
- abort incomplete multipart uploads
- move infrequently accessed originals to Intelligent-Tiering if access patterns justify it
- archive only objects whose retrieval delay is acceptable
- retain hot thumbnails/product images in a low-latency class

Check minimum storage-duration and retrieval charges before choosing Glacier classes. Lifecycle execution is asynchronous.

In S3 → Management → Inventory configurations, create daily/weekly inventory to a separate destination bucket/prefix. Choose CSV/ORC/Parquet and include required metadata fields. Inventory is not real-time.

## Malware scanning architecture

Recommended flow: S3 incoming event → SQS buffer → Lambda container or ECS scanner running ClamAV → promote clean file to clean/ or keep flagged file in quarantine/ → persist scan result. Make the worker idempotent, use DLQ/retries, size limits, timeouts, least-privilege permissions and alerts. Avoid event loops by ensuring scanner output does not trigger the same incoming-prefix notification.

Test with EICAR only in an isolated test bucket. Do not upload real malware. S3 Object Lambda is not generally available to new customers; use a supported image-processing service/origin for thumbnails/WebP transformations.

Acceptance: bucket private, owner enforced, encrypted, presigned access scoped and expiring, CloudFront OAC works, lifecycle and inventory verified, EICAR test quarantined and clean file promoted.

---

# Task 5 — Mixed On-Demand/Spot Auto Scaling and chaos tests

## Preconditions

Complete Tasks 1 and 3. Confirm ECS cluster, ALB, private app subnets, launch template, instance profile and task placement. Maintain On-Demand baseline capacity; never rely only on Spot for the whole lab.

## Launch template and ASG

Create a launch template with ECS-optimized AMI, instance profile, encrypted EBS, app SG and user data to join the correct ECS cluster. Place instances in both private app subnets and disable public IP.

Create an Auto Scaling Group with:
- both private app subnets
- ALB target group attachment
- EC2 and ELB health checks
- mixed instances policy with compatible instance types
- On-Demand base capacity
- Spot percentage above base
- diversified Spot allocation strategy (capacity-optimized is a common option)
- budget-appropriate min/desired/max capacity

Instance types must support the task's CPU, RAM, architecture and network needs.

Create an ECS capacity provider for the ASG, enable managed scaling/termination protection where appropriate and associate it with the cluster/service. Confirm ECS registers instances.

## Lifecycle hooks

Use launch/terminate hooks with bounded heartbeat timeout. Handle events through EventBridge plus Lambda/worker or SQS:
- Launch: wait for bootstrap, ECS registration and readiness before completing.
- Terminate: set ECS container instance to DRAINING, allow tasks to move and ALB targets to deregister, then complete lifecycle action.

Make handlers idempotent and ensure timeout/failure paths prevent instances staying in wait state indefinitely. Do not run DB migrations from lifecycle hooks.

## Scaling policies

Configure target tracking for average CPU utilization and ALB requests per target. The ALB metric uses the correct load balancer and target group dimensions. Set warm-up/cooldown values based on measured EC2 boot, ECS registration and task startup time.

Generate bounded test load only in the lab. Observe CloudWatch metrics and ASG activities.

## Controlled failure tests

Manual termination:
1. Record ASG desired capacity, ECS registered instances, task count and ALB target health.
2. Terminate one EC2 instance in the lab.
3. Observe draining, ASG replacement and ECS task rescheduling.
4. Confirm targets return healthy and requests succeed.
5. Record recovery time and errors.

AZ impairment:
- Do not disable an actual AWS AZ.
- Simulate loss by temporarily excluding one AZ's lab capacity/subnet or suspending that AZ's ASG capacity.
- Keep sufficient capacity in the surviving AZ.
- Observe task placement, target health and app availability.

Acceptance: mixed capacity with On-Demand base, diversified Spot, hooks complete, CPU/request scaling responds, instance replacement works and controlled AZ capacity loss is tolerated.

---

# Task 6 — Route 53, ACM, HTTPS/HSTS, WAF, CloudFront and Lambda@Edge

## DNS and certificates

You need a domain and authority to edit DNS. Create/inspect a public Route 53 hosted zone. If your registrar remains DNS authority, add records there; otherwise delegate nameservers only after verifying hosted zone records.

Request two ACM certificates with DNS validation:
- CloudFront viewer certificate in us-east-1.
- ALB certificate in ap-south-1.

Include the required hostnames (apex, www or app subdomain). Add validation CNAMEs to the authoritative DNS provider and wait for Issued. CloudFront cannot use only a regional ap-south-1 cert; ALB cannot use only the us-east-1 cert.

## ALB HTTPS and HSTS

Add HTTPS listener 443 to ALB and attach the ap-south-1 certificate. Configure HTTP 80 listener to redirect to HTTPS 443. Use a modern TLS policy. Test:

~~~powershell
curl.exe -I http://YOUR_DOMAIN
curl.exe -I https://YOUR_DOMAIN
~~~

Add Strict-Transport-Security only after all intended hostnames/subdomains support HTTPS. Start with conservative max-age. Do not enable includeSubDomains or preload until every subdomain is ready; HSTS can lock browsers into HTTPS when TLS is broken.

## WAF

Create WAF Web ACL in the correct scope:
- CloudFront scope: global, create/manage in us-east-1.
- ALB regional scope: ap-south-1.

Start managed rule groups in Count mode. Inspect sampled requests/logs and tune exclusions for legitimate Evershop paths. Move to Block only after validating false positives. Enable logging to a supported destination. Associate CloudFront ACL with the distribution and regional ACL with ALB if both are required by the design.

## CloudFront private S3 origin

Create distribution with:
- S3 REST endpoint origin
- OAC with SigV4 signing
- bucket policy restricted to that distribution ARN
- HTTPS viewer policy
- cache behavior for public clean images
- appropriate cache/origin request policies

Keep S3 Block Public Access enabled. Test direct S3 access denied and CloudFront access allowed.

For dynamic Evershop pages, use separate behavior/origin and forward only necessary cookies, headers and query strings. Never cache authenticated account, cart, checkout or admin responses as public shared content.

## Signed URLs/cookies

Create a CloudFront trusted key group. Sign URLs/cookies in trusted backend code. Never expose private signing key in frontend or repository. Test unsigned request denied, valid signed request allowed before expiry, and expired/tampered request denied.

## Lambda@Edge

Create the function in us-east-1, publish a numbered version and associate that version (not $LATEST) with the CloudFront behavior. Implement one small function at a time: safe query normalization/filtering, cache header logic or response headers. Keep code small and avoid secrets. Lambda@Edge has restrictions on runtime, environment variables, VPC and package size; check current AWS limits before selecting features. Test rollback by associating previous published version.

For WebP/thumbnail transforms use a supported image processing service/origin. S3 Object Lambda is not generally available to new customers.

## DNS failover to static maintenance site

Create a static maintenance site in a separate S3 bucket behind its own CloudFront distribution/OAC. Configure Route 53 failover records and health checks. DNS failover changes DNS answers, not HTTP response/redirect. Recursive resolver caching and TTL mean failover is not instant. Test from more than one resolver and record convergence time. A health check may not detect every application-level failure.

## Cache hit ratio

Enable CloudFront metrics/logging. Warm a known set of static objects, request them repeatedly from different geographic test locations and compare CacheHitRate, latency and origin requests. Evaluate cacheable static behavior separately from dynamic pages; low hit ratio for dynamic checkout/account pages is expected.

Acceptance: authoritative DNS correct, both regional certificates issued, HTTPS redirect works, HSTS safely configured, WAF tested Count then Block, OAC protects private S3, signed URL tests pass, Lambda@Edge version and rollback tested, maintenance failover measured, cache ratio measured across locations.

---

# Final validation, evidence and cleanup

Use tests/ACCEPTANCE-CHECKLIST.md and mark a task complete only after evidence exists. Save screenshots, command outputs, timestamps, metric snapshots and test results in a local evidence folder outside Git if they contain account/resource identifiers.

## Cost and teardown

After the lab:
1. Disable traffic generators and scheduled jobs.
2. Remove CloudFront distributions only after disabling them and waiting for deployment; this may take time.
3. Delete WAF associations/Web ACLs after dependencies are removed.
4. Empty versioned S3 buckets, including all object versions and delete markers, before deleting buckets.
5. Delete ECS services, capacity providers, ASGs, launch templates, ALB and target groups in dependency order.
6. Delete RDS only after verifying backups/PITR evidence is no longer needed; take a final snapshot if required.
7. Delete NAT Gateway and release EIPs.
8. Run Terraform destroy for Terraform-managed network resources only after all dependent resources are removed and after reviewing the destroy plan.
9. Check Billing/Cost Explorer and resource consoles for leftovers.

Do not delete a resource just because it is listed here if it contains data you need. Keep Terraform state private and encrypted. Never commit state, plan files, tfvars with secrets, environment files, private keys or database dumps.
