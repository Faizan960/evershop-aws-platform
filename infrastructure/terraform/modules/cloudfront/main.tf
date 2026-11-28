variable "project_name" { type = string }
variable "images_bucket_id" { type = string }
variable "images_bucket_arn" { type = string }
variable "images_bucket_regional_domain" { type = string }
variable "tags" {
  type    = map(string)
  default = {}
}

resource "aws_cloudfront_origin_access_control" "s3" {
  name                              = "${var.project_name}-s3-oac"
  description                       = "OAC for private Evershop product images"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_cloudfront_function" "viewer_request" {
  name    = "${var.project_name}-viewer-request"
  runtime = "cloudfront-js-2.0"
  publish = true
  code    = file("${path.root}/../../lambda/edge-functions/viewer-request.js")
}

resource "aws_cloudfront_function" "viewer_response" {
  name    = "${var.project_name}-viewer-response"
  runtime = "cloudfront-js-2.0"
  publish = true
  code    = file("${path.root}/../../lambda/edge-functions/viewer-response.js")
}

resource "aws_cloudfront_cache_policy" "images" {
  name        = "${var.project_name}-images-cache"
  default_ttl = 86400
  max_ttl     = 31536000
  min_ttl     = 60

  parameters_in_cache_key_and_forwarded_to_origin {
    cookies_config { cookie_behavior = "none" }
    headers_config { header_behavior = "none" }
    query_strings_config {
      query_string_behavior = "whitelist"
      query_strings { items = ["w", "format"] }
    }
  }
}

resource "aws_cloudfront_public_key" "signing" {
  comment     = "Evershop CloudFront signed URL public key"
  encoded_key = file("${path.module}/cf-public-key.pem")
  name        = "${var.project_name}-signing-key"
}

resource "aws_cloudfront_key_group" "signing" {
  comment = "Evershop trusted key group"
  items   = [aws_cloudfront_public_key.signing.id]
  name    = "${var.project_name}-signing-group"
}

resource "aws_cloudfront_distribution" "images" {
  enabled             = true
  is_ipv6_enabled     = true
  comment             = "Evershop private product images CDN"
  default_root_object = "index.html"

  origin {
    domain_name              = var.images_bucket_regional_domain
    origin_id                = "s3-product-images"
    origin_access_control_id = aws_cloudfront_origin_access_control.s3.id
  }

  default_cache_behavior {
    allowed_methods        = ["GET", "HEAD", "OPTIONS"]
    cached_methods         = ["GET", "HEAD"]
    target_origin_id       = "s3-product-images"
    viewer_protocol_policy = "redirect-to-https"
    cache_policy_id        = aws_cloudfront_cache_policy.images.id

    function_association {
      event_type   = "viewer-request"
      function_arn = aws_cloudfront_function.viewer_request.arn
    }
    function_association {
      event_type   = "viewer-response"
      function_arn = aws_cloudfront_function.viewer_response.arn
    }
  }

  ordered_cache_behavior {
    path_pattern           = "/private/*"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    target_origin_id       = "s3-product-images"
    viewer_protocol_policy = "redirect-to-https"
    cache_policy_id        = aws_cloudfront_cache_policy.images.id
    trusted_key_groups     = [aws_cloudfront_key_group.signing.id]
  }

  restrictions {
    geo_restriction { restriction_type = "none" }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }

  tags = var.tags
}

resource "aws_s3_bucket_policy" "images_oac" {
  bucket = var.images_bucket_id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "AllowCloudFrontOAC"
      Effect    = "Allow"
      Principal = { Service = "cloudfront.amazonaws.com" }
      Action    = "s3:GetObject"
      Resource  = "${var.images_bucket_arn}/*"
      Condition = {
        StringEquals = {
          "AWS:SourceArn" = aws_cloudfront_distribution.images.arn
        }
      }
    }]
  })
}

output "cloudfront_distribution_id" { value = aws_cloudfront_distribution.images.id }
output "cloudfront_domain_name" { value = aws_cloudfront_distribution.images.domain_name }
output "cloudfront_public_key_id" { value = aws_cloudfront_public_key.signing.id }
