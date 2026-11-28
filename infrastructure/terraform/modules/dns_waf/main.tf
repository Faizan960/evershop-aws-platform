variable "project_name" { type = string }
variable "account_id" { type = string }
variable "alb_arn" { type = string }
variable "domain_name" {
  type    = string
  default = ""
}
variable "tags" {
  type    = map(string)
  default = {}
}

resource "aws_wafv2_web_acl" "alb" {
  name        = "${var.project_name}-alb-waf"
  description = "Regional WAFv2 for Evershop ALB - Free Plan compatible"
  scope       = "REGIONAL"

  default_action {
    allow {}
  }

  rule {
    name     = "aws-managed-common-owasp"
    priority = 1
    override_action {
      none {}
    }
    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesCommonRuleSet"
        vendor_name = "AWS"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.project_name}-owasp-common"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "rate-limit-2000"
    priority = 2
    action {
      block {}
    }
    statement {
      rate_based_statement {
        limit              = 2000
        aggregate_key_type = "IP"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.project_name}-rate-limit"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "${var.project_name}-alb-waf"
    sampled_requests_enabled   = true
  }
  tags = var.tags
}

resource "aws_wafv2_web_acl_association" "alb" {
  resource_arn = var.alb_arn
  web_acl_arn  = aws_wafv2_web_acl.alb.arn
}

resource "aws_s3_bucket" "maintenance" {
  bucket = "${var.project_name}-maintenance-${var.account_id}"
  tags   = var.tags
}

resource "aws_s3_bucket_website_configuration" "maintenance" {
  bucket = aws_s3_bucket.maintenance.id
  index_document { suffix = "index.html" }
}

resource "aws_s3_object" "maintenance_page" {
  bucket       = aws_s3_bucket.maintenance.id
  key          = "index.html"
  content      = "<html><body><h1>Evershop Maintenance</h1><p>We will be back shortly.</p></body></html>"
  content_type = "text/html"
}

resource "aws_route53_zone" "main" {
  count = var.domain_name != "" ? 1 : 0
  name  = var.domain_name
  tags  = var.tags
}

resource "aws_acm_certificate" "alb" {
  count             = var.domain_name != "" ? 1 : 0
  domain_name       = var.domain_name
  validation_method = "DNS"
  tags              = var.tags
}

output "waf_web_acl_arn" { value = aws_wafv2_web_acl.alb.arn }
output "maintenance_bucket" { value = aws_s3_bucket.maintenance.id }
