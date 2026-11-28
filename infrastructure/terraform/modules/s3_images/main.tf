variable "project_name" { type = string }
variable "account_id" { type = string }
variable "tags" {
  type    = map(string)
  default = {}
}

resource "aws_s3_bucket" "images" {
  bucket = "${var.project_name}-product-images-${var.account_id}"
  tags   = var.tags
}

resource "aws_s3_bucket_ownership_controls" "images" {
  bucket = aws_s3_bucket.images.id
  rule { object_ownership = "BucketOwnerEnforced" }
}

resource "aws_s3_bucket_public_access_block" "images" {
  bucket                  = aws_s3_bucket.images.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "images" {
  bucket = aws_s3_bucket.images.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "images" {
  bucket = aws_s3_bucket.images.id
  rule {
    apply_server_side_encryption_by_default { sse_algorithm = "AES256" }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "images" {
  bucket = aws_s3_bucket.images.id
  rule {
    id     = "tiering-and-glacier"
    status = "Enabled"
    transition {
      days          = 30
      storage_class = "INTELLIGENT_TIERING"
    }
    transition {
      days          = 90
      storage_class = "GLACIER"
    }
  }
}

resource "aws_s3_bucket" "quarantine" {
  bucket = "${var.project_name}-quarantine-${var.account_id}"
  tags   = var.tags
}

resource "aws_s3_bucket_public_access_block" "quarantine" {
  bucket                  = aws_s3_bucket.quarantine.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_inventory" "images" {
  bucket                   = aws_s3_bucket.images.id
  name                     = "daily-inventory"
  included_object_versions = "Current"
  schedule { frequency = "Daily" }
  destination {
    bucket {
      format     = "CSV"
      bucket_arn = aws_s3_bucket.quarantine.arn
      prefix     = "inventory/"
    }
  }
}

data "archive_file" "malware_scanner" {
  type        = "zip"
  source_file = "${path.root}/../../lambda/malware-scanner/handler.py"
  output_path = "${path.module}/malware-scanner.zip"
}

data "archive_file" "image_processor" {
  type        = "zip"
  source_dir  = "${path.root}/../../lambda/image-processor/package"
  output_path = "${path.module}/image-processor.zip"
}

resource "aws_iam_role" "lambda_exec" {
  name = "${var.project_name}-image-lambda-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
    }]
  })
  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "lambda_basic" {
  role       = aws_iam_role.lambda_exec.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy" "lambda_s3" {
  name = "${var.project_name}-image-lambda-s3"
  role = aws_iam_role.lambda_exec.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject", "s3:PutObjectTagging"]
      Resource = ["${aws_s3_bucket.images.arn}/*", "${aws_s3_bucket.quarantine.arn}/*"]
    }]
  })
}

resource "aws_lambda_function" "malware_scanner" {
  function_name    = "${var.project_name}-malware-scanner"
  role             = aws_iam_role.lambda_exec.arn
  handler          = "handler.lambda_handler"
  runtime          = "python3.12"
  filename         = data.archive_file.malware_scanner.output_path
  source_code_hash = data.archive_file.malware_scanner.output_base64sha256
  environment {
    variables = { QUARANTINE_BUCKET = aws_s3_bucket.quarantine.id }
  }
  tags = var.tags
}

resource "aws_lambda_function" "image_processor" {
  function_name    = "${var.project_name}-image-processor"
  role             = aws_iam_role.lambda_exec.arn
  handler          = "handler.lambda_handler"
  runtime          = "python3.12"
  timeout          = 15
  memory_size      = 256
  filename         = data.archive_file.image_processor.output_path
  source_code_hash = data.archive_file.image_processor.output_base64sha256
  environment {
    variables = { IMAGES_BUCKET = aws_s3_bucket.images.id }
  }
  tags = var.tags
}

resource "aws_lambda_function_url" "image_processor" {
  function_name      = aws_lambda_function.image_processor.function_name
  authorization_type = "NONE"
}

resource "aws_lambda_permission" "s3_invoke_scanner" {
  statement_id  = "AllowS3Invoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.malware_scanner.function_name
  principal     = "s3.amazonaws.com"
  source_arn    = aws_s3_bucket.images.arn
}

resource "aws_s3_bucket_notification" "images" {
  bucket = aws_s3_bucket.images.id
  lambda_function {
    lambda_function_arn = aws_lambda_function.malware_scanner.arn
    events              = ["s3:ObjectCreated:*"]
  }
  depends_on = [aws_lambda_permission.s3_invoke_scanner]
}

output "images_bucket_id" { value = aws_s3_bucket.images.id }
output "images_bucket_arn" { value = aws_s3_bucket.images.arn }
output "images_bucket_regional_domain" { value = aws_s3_bucket.images.bucket_regional_domain_name }
output "quarantine_bucket_id" { value = aws_s3_bucket.quarantine.id }
output "image_processor_url" { value = aws_lambda_function_url.image_processor.function_url }
