variable "project_name" { type = string }
variable "rds_connect_policy_arn" { type = string }
variable "db_endpoint" { type = string }
variable "db_name" { type = string }
variable "app_subnet_ids" { type = list(string) }
variable "app_security_group_id" { type = string }
variable "tags" {
  type    = map(string)
  default = {}
}

resource "aws_iam_role" "smoke_test" {
  name = "${var.project_name}-rds-smoke-test-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
    }]
  })
  tags = merge(var.tags, { Purpose = "temporary-iam-smoke-test" })
}

resource "aws_iam_role_policy_attachment" "smoke_test_vpc" {
  role       = aws_iam_role.smoke_test.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

resource "aws_iam_role_policy_attachment" "smoke_test_rds" {
  role       = aws_iam_role.smoke_test.name
  policy_arn = var.rds_connect_policy_arn
}

data "archive_file" "smoke_test" {
  type        = "zip"
  source_dir  = "${path.root}/../../lambda/rds-iam-smoke-test/package"
  output_path = "${path.module}/rds-iam-smoke-test.zip"
}

resource "aws_lambda_function" "smoke_test" {
  function_name    = "${var.project_name}-rds-iam-smoke-test"
  role             = aws_iam_role.smoke_test.arn
  handler          = "handler.lambda_handler"
  runtime          = "python3.12"
  timeout          = 30
  filename         = data.archive_file.smoke_test.output_path
  source_code_hash = data.archive_file.smoke_test.output_base64sha256

  vpc_config {
    subnet_ids         = var.app_subnet_ids
    security_group_ids = [var.app_security_group_id]
  }

  environment {
    variables = {
      DB_HOST = var.db_endpoint
      DB_PORT = "3306"
      DB_NAME = var.db_name
      DB_USER = "evershop_app"
    }
  }

  tags = merge(var.tags, { Purpose = "temporary-iam-smoke-test" })
}

output "smoke_test_function_name" { value = aws_lambda_function.smoke_test.function_name }
output "smoke_test_role_arn" { value = aws_iam_role.smoke_test.arn }
