variable "project_name" { type = string }
variable "rds_connect_policy_arn" { type = string }
variable "db_endpoint" { type = string }
variable "db_name" { type = string }
variable "db_app_user" {
  type    = string
  default = "evershop_app"
}
variable "app_subnet_ids" { type = list(string) }
variable "app_security_group_id" { type = string }
variable "secret_arn" { type = string }
variable "tags" {
  type    = map(string)
  default = {}
}

# ── ECS task-execution role ───────────────────────────────────────────────────
resource "aws_iam_role" "ecs_task_execution" {
  name = "${var.project_name}-ecs-task-execution-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
    }]
  })
  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "ecs_task_execution" {
  role       = aws_iam_role.ecs_task_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# ── ECS application task role (evershop_app DML via IAM auth) ────────────────
resource "aws_iam_role" "ecs_app" {
  name = "${var.project_name}-ecs-app-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
    }]
  })
  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "app_rds_connect" {
  role       = aws_iam_role.ecs_app.name
  policy_arn = var.rds_connect_policy_arn
}

resource "aws_iam_role_policy" "app_s3_images" {
  name = "${var.project_name}-app-s3-images"
  role = aws_iam_role.ecs_app.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:PutObject", "s3:GetObject", "s3:DeleteObject"]
        Resource = "arn:aws:s3:::${var.project_name}-product-images-861754177663/*"
      },
      {
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = "arn:aws:s3:::${var.project_name}-product-images-861754177663"
      }
    ]
  })
}

# ── ECS EC2 instance role ─────────────────────────────────────────────────────
resource "aws_iam_role" "ecs_instance" {
  name = "${var.project_name}-ecs-instance-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "ecs_instance_ec2" {
  role       = aws_iam_role.ecs_instance.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEC2ContainerServiceforEC2Role"
}

resource "aws_iam_role_policy_attachment" "ecs_instance_ssm" {
  role       = aws_iam_role.ecs_instance.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ecs_instance" {
  name = "${var.project_name}-ecs-instance-profile"
  role = aws_iam_role.ecs_instance.name
}

# ── SSM parameters for runtime config ────────────────────────────────────────
resource "aws_ssm_parameter" "db_host" {
  name  = "/${var.project_name}/db/host"
  type  = "String"
  value = var.db_endpoint
  tags  = var.tags
}

resource "aws_ssm_parameter" "db_name" {
  name  = "/${var.project_name}/db/name"
  type  = "String"
  value = var.db_name
  tags  = var.tags
}

resource "aws_ssm_parameter" "db_user" {
  name  = "/${var.project_name}/db/user"
  type  = "String"
  value = var.db_app_user
  tags  = var.tags
}

# ── Bootstrap Lambda IAM role ─────────────────────────────────────────────────
resource "aws_iam_role" "rds_bootstrap" {
  name = "${var.project_name}-rds-bootstrap-role"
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

resource "aws_iam_role_policy_attachment" "bootstrap_vpc" {
  role       = aws_iam_role.rds_bootstrap.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

resource "aws_iam_role_policy" "bootstrap_secrets" {
  name = "${var.project_name}-bootstrap-secrets"
  role = aws_iam_role.rds_bootstrap.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue"]
      Resource = [var.secret_arn]
    }]
  })
}

# ── Bootstrap Lambda (VPC-attached, no public URL) ────────────────────────────
data "archive_file" "rds_bootstrap" {
  type        = "zip"
  source_dir  = "${path.root}/../../lambda/rds-bootstrap/package"
  output_path = "${path.module}/rds-bootstrap.zip"
}

resource "aws_lambda_function" "rds_bootstrap" {
  function_name    = "${var.project_name}-rds-bootstrap"
  role             = aws_iam_role.rds_bootstrap.arn
  handler          = "handler.lambda_handler"
  runtime          = "python3.12"
  timeout          = 60
  filename         = data.archive_file.rds_bootstrap.output_path
  source_code_hash = data.archive_file.rds_bootstrap.output_base64sha256

  vpc_config {
    subnet_ids         = var.app_subnet_ids
    security_group_ids = [var.app_security_group_id]
  }

  environment {
    variables = {
      DB_HOST    = var.db_endpoint
      DB_PORT    = "3306"
      DB_NAME    = var.db_name
      SECRET_ARN = var.secret_arn
    }
  }

  tags = merge(var.tags, { Purpose = "one-time-bootstrap" })
}

# ── Outputs ────────────────────────────────────────────────────────────────────
output "ecs_task_execution_role_arn" { value = aws_iam_role.ecs_task_execution.arn }
output "ecs_app_role_arn" { value = aws_iam_role.ecs_app.arn }
output "ecs_app_role_name" { value = aws_iam_role.ecs_app.name }
output "ecs_instance_profile_arn" { value = aws_iam_instance_profile.ecs_instance.arn }
output "db_host_ssm_arn" { value = aws_ssm_parameter.db_host.arn }
output "rds_bootstrap_function_arn" { value = aws_lambda_function.rds_bootstrap.arn }
output "rds_bootstrap_function_name" { value = aws_lambda_function.rds_bootstrap.function_name }
