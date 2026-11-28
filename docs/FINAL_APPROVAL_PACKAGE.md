# Final Approval Package
## Evershop AWS Platform — Six-Stage Deployment Readiness

> **No `terraform apply` has been executed. No existing AWS resource has been modified.**
> All plans are review artifacts. Saved stage plans are stale after any apply; fresh plans must be generated per the deployment procedure below.

---

## 1 · Plan Reconciliation (Evidence-Based)

### 1.1 Raw plan summaries (from saved binary plans, `terraform show -json`)

| Stage | Plan file | Raw `Plan: X to add` | Unique to this stage | Overlapping addresses |
|---|---|---|---|---|
| 1 (original) | `stage1.tfplan` | 11 | 11 | 0 |
| 2 | `stage2.tfplan` | 21 | 19 | 2 |
| 3 | `stage3.tfplan` | 17 | 16 | 1 |
| 4 | `stage4.tfplan` | 9 | 4 | 5 |
| 5 | `stage5.tfplan` | 6 | 5 | 1 |
| 6 | `stage6.tfplan` | 7 | 6 | 1 |
| **Total raw** | | **71** | | |
| **Deduplicated** | | **62** | | |

### 1.2 Overlap matrix (addresses appearing in more than one stage plan)

| Resource address | S1 | S2 | S3 | S4 | S5 | S6 |
|---|:---:|:---:|:---:|:---:|:---:|:---:|
| `module.database_iam.aws_iam_role.ecs_app` | ✓ | ✓ | | | | |
| `module.database_iam.aws_iam_role.ecs_task_execution` | ✓ | ✓ | | | | |
| `module.database_iam.aws_iam_instance_profile.ecs_instance` | ✓ | | | ✓ | | |
| `module.database_iam.aws_iam_role.ecs_instance` | ✓ | | | ✓ | | |
| `module.ecr_ecs.aws_ecs_cluster.main` | | | | ✓ | | |
| `module.alb.aws_lb.main` | | ✓ | | ✓ | ✓ | |
| `module.alb.aws_lb_target_group.blue` | | ✓ | | ✓ | | |
| `module.s3_images.aws_s3_bucket.images` | | | ✓ | | | ✓ |

> **Why overlaps exist:** Each targeted plan was generated against an **empty state** (before any stage was applied). Terraform therefore included all transitive dependencies of each target. These are not duplicate resources — they are the same resource address appearing in multiple *review* plans. When deployed sequentially (state refreshed between stages), each address is created exactly once.

### 1.3 Explanation of discrepancies

| Discrepancy | Explanation |
|---|---|
| Stage 2 raw = 21, unique = 19 | Stage 2 plans include `module.database_iam.aws_iam_role.ecs_app` and `module.database_iam.aws_iam_role.ecs_task_execution` as transitive dependencies of `ecr_ecs` |
| Stage 4 raw = 9, unique = 4 | Stage 4 plans include 5 addresses already counted in Stages 1 and 2 (instance role, instance profile, ECS cluster, ALB, blue TG) |
| Stage 5 raw = 6, unique = 5 | ALB reappears as transitive dependency of `wafv2_web_acl_association` |
| Stage 6 raw = 7, unique = 6 | `s3_images.aws_s3_bucket.images` reappears as dependency of `cloudfront.aws_s3_bucket_policy.images_oac` |
| **Missing CodePipeline** | `module.cicd` does not contain an `aws_codepipeline` resource — it has CodeBuild, CodeDeploy, and an artifacts bucket. A `aws_codepipeline` resource must be added to `modules/cicd/main.tf`; it also requires a GitHub CodeConnections authorization (USER INPUT REQUIRED). |
| **Lambda invocation permission (Stage 3)** | `module.s3_images.aws_lambda_permission.s3_invoke_scanner` is correctly present in Stage 3 (confirmed in plan JSON). It is 1 of the 17 raw resources. No discrepancy. |

### 1.4 Deduplicated unique resource inventory (62 original + 4 bootstrap + 2 CodePipeline IAM = **68 unique**; 69 when `codestar_connection_arn` is set)

**Stage 1 — `database_iam` (15, revised with bootstrap Lambda) — `plans/stage1-rev4.tfplan`**
1. `module.database_iam.aws_iam_role.ecs_task_execution`
2. `module.database_iam.aws_iam_role.ecs_app`
3. `module.database_iam.aws_iam_role.ecs_instance`
4. `module.database_iam.aws_iam_role_policy_attachment.ecs_task_execution`
5. `module.database_iam.aws_iam_role_policy_attachment.app_rds_connect`
6. `module.database_iam.aws_iam_role_policy_attachment.ecs_instance_ec2`
7. `module.database_iam.aws_iam_role_policy_attachment.ecs_instance_ssm`
8. `module.database_iam.aws_iam_instance_profile.ecs_instance`
9. `module.database_iam.aws_ssm_parameter.db_host`
10. `module.database_iam.aws_ssm_parameter.db_name`
11. `module.database_iam.aws_ssm_parameter.db_user`
12. `module.database_iam.aws_iam_role.rds_bootstrap` *(new)*
13. `module.database_iam.aws_iam_role_policy_attachment.bootstrap_vpc` *(new)*
14. `module.database_iam.aws_iam_role_policy.bootstrap_secrets` *(new)*
15. `module.database_iam.aws_lambda_function.rds_bootstrap` *(new)*

**Stage 2 — `alb` + `ecr_ecs` + `cicd` (19 unique, fresh plan required)**
16. `module.alb.aws_lb.main`
17. `module.alb.aws_lb_target_group.blue`
18. `module.alb.aws_lb_target_group.green`
19. `module.alb.aws_lb_listener.http`
20. `module.ecr_ecs.aws_ecr_repository.app`
21. `module.ecr_ecs.aws_ecr_lifecycle_policy.app`
22. `module.ecr_ecs.aws_ecs_cluster.main`
23. `module.ecr_ecs.aws_cloudwatch_log_group.ecs`
24. `module.ecr_ecs.aws_ecs_task_definition.app`
25. `module.ecr_ecs.aws_ecs_service.app`
26. `module.cicd.aws_s3_bucket.artifacts`
27. `module.cicd.aws_s3_bucket_public_access_block.artifacts`
28. `module.cicd.aws_iam_role.codebuild`
29. `module.cicd.aws_iam_role_policy.codebuild`
30. `module.cicd.aws_codebuild_project.app`
31. `module.cicd.aws_iam_role.codedeploy`
32. `module.cicd.aws_iam_role_policy_attachment.codedeploy_ecs`
33. `module.cicd.aws_codedeploy_app.ecs`
34. `module.cicd.aws_codedeploy_deployment_group.ecs`
35. `module.cicd.aws_iam_role.codepipeline` *(added with CodePipeline)*
36. `module.cicd.aws_iam_role_policy.codepipeline` *(added with CodePipeline)*
⚠️ `module.cicd.aws_codepipeline.app` — **Implemented in `modules/cicd/main.tf` with `count = var.codestar_connection_arn != "" ? 1 : 0` (USER INPUT REQUIRED for OAuth ARN)**

**Stage 3 — `s3_images` (17 unique, fresh plan required)**
35–51 (all confirmed from plan JSON — see section 1.1)

**Stage 4 — `autoscaling` (4 unique, fresh plan required)**
52. `module.autoscaling.aws_launch_template.ecs`
53. `module.autoscaling.aws_autoscaling_group.ecs`
54. `module.autoscaling.aws_autoscaling_policy.cpu`
55. `module.autoscaling.aws_autoscaling_policy.alb_requests`

**Stage 5 — `dns_waf` (5 unique, fresh plan required)**
56. `module.dns_waf.aws_wafv2_web_acl.alb`
57. `module.dns_waf.aws_wafv2_web_acl_association.alb`
58. `module.dns_waf.aws_s3_bucket.maintenance`
59. `module.dns_waf.aws_s3_bucket_website_configuration.maintenance`
60. `module.dns_waf.aws_s3_object.maintenance_page`

**Stage 6 — `cloudfront` (6 unique, fresh plan required)**
61. `module.cloudfront.aws_cloudfront_origin_access_control.s3`
62. `module.cloudfront.aws_cloudfront_function.viewer_request`
63. `module.cloudfront.aws_cloudfront_function.viewer_response`
64. `module.cloudfront.aws_cloudfront_cache_policy.images`
65. `module.cloudfront.aws_cloudfront_distribution.images`
66. `module.cloudfront.aws_s3_bucket_policy.images_oac`

---

## 2 · Corrected Staged Deployment Procedure

> Saved plans (`stage1.tfplan` through `stage6.tfplan`) are **review artifacts only**. The revised Stage 1 plan is `plans/stage1-rev2.tfplan`. All other stages must generate fresh plans after each prior stage apply.

```powershell
$env:AWS_PROFILE = "evershop-terraform"
cd infrastructure/terraform

# STAGE 1
# Review stage1-rev2.tfplan, obtain approval, then:
terraform apply "plans/stage1-rev2.tfplan"

# Invoke bootstrap Lambda (after Stage 1)
aws lambda invoke --function-name evershop-aws-platform-rds-bootstrap `
  --payload '{"action":"bootstrap"}' --region ap-south-1 `
  --profile evershop-terraform response.json; Get-Content response.json

# STAGE 2 (fresh plan after Stage 1 state)
terraform plan -target=module.alb -target=module.ecr_ecs -target=module.cicd `
  -out=plans/stage2-fresh.tfplan
# Review and obtain approval, then:
terraform apply "plans/stage2-fresh.tfplan"

# STAGES 3–6 follow the same pattern:
# plan → review → obtain approval → apply → next stage plan
```

---

## 3 · External User-Input Dependencies

| Dependency | Required for | Action |
|---|---|---|
| GitHub CodeConnections OAuth | `aws_codepipeline` (Stage 2, missing resource) | AWS Console → Developer Tools → Connections → Authorize |
| Registered domain name | Route 53 zone + ACM cert (Stage 5) | Set `domain_name` variable; delegate NS records |
| ACM DNS validation CNAME | HTTPS listener | Add records after Stage 5 apply |
| mysql-connector-python Lambda layer | Bootstrap Lambda (Stage 1) | Build layer or use public ARN before Stage 1 apply |

---

## 4 · Free Plan and Compliance Checklist

| Check | Status |
|---|---|
| No cross-region deployment | ✅ All resources `ap-south-1` |
| No Lambda@Edge | ✅ CloudFront Functions only |
| No Multi-AZ RDS | ✅ Single-AZ; not attempted |
| No S3 Object Lambda | ✅ Regional Lambda + Function URL substitute |
| No AWS FIS | ✅ Manual `resilience-test.ps1` substitute |
| No GuardDuty | ✅ Not enabled |
| No Glacier Deep Archive | ✅ Lifecycle ends at Glacier Flexible Retrieval |
| No unsupported trial/legacy assumptions | ✅ 12-month free tier not assumed |
| No modifications to existing VPC/NAT/RDS | ✅ `terraform plan` shows 0 changes to existing |
| Existing S3 Terraform backend preserved | ✅ `versions.tf` unchanged |
| `terraform validate` | ✅ Success |

---

## 5 · Final Classification

| Area | Classification |
|---|---|
| Terraform validation | ✅ **PASS** |
| Stage 1 revised plan (15 resources, +bootstrap) | ✅ **PASS** |
| Stages 2–6 review artifacts (0 existing destroyed) | ✅ **PASS** |
| EC2 architecture (`x86_64` only) | ✅ **PASS** |
| DB permission separation (app DML / migrator DDL) | ✅ **PASS** |
| RDS bootstrap Lambda (VPC-attached, no public URL) | ✅ **PASS** |
| Free plan + cross-region compliance | ✅ **PASS** |
| Evershop commerce application | ⚠️ **NEEDS CORRECTION** |
| CodePipeline `aws_codepipeline` resource | ⚠️ **NEEDS CORRECTION** |
| GitHub CodeConnections / Domain / ACM | ⚠️ **USER INPUT REQUIRED** |
| Multi-AZ RDS / FIS / S3 OL / Lambda@Edge | ❌ **UNSUPPORTED** (correctly documented, not attempted) |

---

**Awaiting explicit human approval before executing any `terraform apply`.**
