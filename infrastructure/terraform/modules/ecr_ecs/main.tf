variable "project_name" { type = string }
variable "region" { type = string }
variable "ecs_task_execution_role_arn" { type = string }
variable "ecs_app_role_arn" { type = string }
variable "blue_tg_arn" { type = string }
variable "green_tg_arn" { type = string }
variable "prod_listener_rule_arn" { type = string }
variable "db_host_ssm_arn" { type = string }
variable "pg_host_ssm_arn" { type = string }
variable "pg_db_ssm_arn" { type = string }
variable "pg_secret_arn" { type = string }
variable "alb_dns_name" { type = string }
variable "image_tag" {
  type    = string
  default = "bdb8537"
}
variable "tags" {
  type    = map(string)
  default = {}
}

resource "aws_iam_role" "ecs_lb_infra" {
  name = "${var.project_name}-ecs-lb-infra-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "ecs.amazonaws.com" }
    }]
  })
  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "ecs_lb_infra" {
  role       = aws_iam_role.ecs_lb_infra.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonECSInfrastructureRolePolicyForLoadBalancers"
}

resource "aws_iam_role_policy" "ecs_exec_pg_secrets" {
  name = "${var.project_name}-ecs-exec-pg-secrets"
  role = "${var.project_name}-ecs-task-execution-role"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = [var.pg_secret_arn]
      },
      {
        Effect   = "Allow"
        Action   = ["ssm:GetParameters", "ssm:GetParameter"]
        Resource = [var.db_host_ssm_arn, var.pg_host_ssm_arn, var.pg_db_ssm_arn]
      }
    ]
  })
}

resource "aws_ecr_repository" "app" {
  name                 = "${var.project_name}-app"
  image_tag_mutability = "IMMUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }
  tags = var.tags
}

resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name
  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep last 10 images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 10
      }
      action = { type = "expire" }
    }]
  })
}

resource "aws_ecs_cluster" "main" {
  name = "${var.project_name}-cluster"
  setting {
    name  = "containerInsights"
    value = "disabled"
  }
  tags = var.tags
}

resource "aws_cloudwatch_log_group" "ecs" {
  name              = "/ecs/${var.project_name}-app"
  retention_in_days = 7
  tags              = var.tags
}

resource "aws_ecs_task_definition" "app" {
  family                   = "${var.project_name}-app"
  network_mode             = "bridge"
  requires_compatibilities = ["EC2"]
  cpu                      = "512"
  memory                   = "1536"
  execution_role_arn       = var.ecs_task_execution_role_arn
  task_role_arn            = var.ecs_app_role_arn

  container_definitions = jsonencode([{
    name      = "evershop"
    image     = "${aws_ecr_repository.app.repository_url}:${var.image_tag}"
    essential = true
    portMappings = [{
      containerPort = 3000
      protocol      = "tcp"
    }]
    environment = [
      { name = "DB_PORT", value = "5432" },
      { name = "DB_SSLMODE", value = "require" },
      { name = "NODE_ENV", value = "production" },
      { name = "PORT", value = "3000" },
      { name = "AWS_REGION", value = var.region },
      { name = "AWS_BUCKET_NAME", value = "${var.project_name}-product-images-861754177663" },
      { name = "IMAGE_ALLOWED_HOSTS", value = "d2jgr77l1nhmsi.cloudfront.net,${var.project_name}-product-images-861754177663.s3.${var.region}.amazonaws.com" },
      { name = "EVERSHOP_HOME_URL", value = "http://${var.alb_dns_name}" }
    ]
    secrets = [
      { name = "DB_HOST", valueFrom = var.pg_host_ssm_arn },
      { name = "DB_NAME", valueFrom = var.pg_db_ssm_arn },
      { name = "DB_USER", valueFrom = "${var.pg_secret_arn}:username::" },
      { name = "DB_PASSWORD", valueFrom = "${var.pg_secret_arn}:password::" }
    ]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = aws_cloudwatch_log_group.ecs.name
        "awslogs-region"        = var.region
        "awslogs-stream-prefix" = "ecs"
      }
    }
  }])
  tags = var.tags
}

resource "aws_ecs_service" "app" {
  name            = "${var.project_name}-service"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.app.arn
  desired_count   = 1
  launch_type     = "EC2"

  deployment_controller {
    type = "ECS"
  }

  deployment_configuration {
    strategy             = "BLUE_GREEN"
    bake_time_in_minutes = "1"
  }

  load_balancer {
    target_group_arn = var.blue_tg_arn
    container_name   = "evershop"
    container_port   = 3000

    advanced_configuration {
      alternate_target_group_arn = var.green_tg_arn
      production_listener_rule   = var.prod_listener_rule_arn
      role_arn                   = aws_iam_role.ecs_lb_infra.arn
    }
  }

  depends_on = [aws_iam_role_policy_attachment.ecs_lb_infra]
  tags       = var.tags
}

output "ecr_repository_url" { value = aws_ecr_repository.app.repository_url }
output "ecr_repository_name" { value = aws_ecr_repository.app.name }
output "ecs_cluster_name" { value = aws_ecs_cluster.main.name }
output "ecs_cluster_id" { value = aws_ecs_cluster.main.id }
output "ecs_service_name" { value = aws_ecs_service.app.name }
