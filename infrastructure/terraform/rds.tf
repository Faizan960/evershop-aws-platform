# ==========================================
# Evershop - Secure RDS MySQL
# ==========================================

variable "db_engine_version" {
  description = "Pinned RDS MySQL engine version"
  type        = string
  default     = "8.4.13"
}

variable "db_instance_class" {
  description = "RDS DB instance class"
  type        = string
  default     = "db.t4g.micro"
}

variable "db_allocated_storage" {
  description = "Initial database storage in GiB"
  type        = number
  default     = 20
}

variable "db_backup_retention_period" {
  description = "Automated backup retention in days"
  type        = number
  default     = 1
}

data "aws_caller_identity" "current" {}

# Database subnet group
resource "aws_db_subnet_group" "mysql" {
  name        = "${var.project_name}-mysql-subnets"
  description = "Isolated database subnets for Evershop"

  subnet_ids = [
    aws_subnet.db_a.id,
    aws_subnet.db_b.id
  ]

  tags = {
    Name = "${var.project_name}-mysql-subnets"
  }
}

# Enforce TLS for MySQL connections
resource "aws_db_parameter_group" "mysql" {
  name        = "${var.project_name}-mysql84"
  family      = "mysql8.4"
  description = "Evershop MySQL 8.4 security parameters"

  parameter {
    name         = "require_secure_transport"
    value        = "1"
    apply_method = "immediate"
  }

  tags = {
    Name = "${var.project_name}-mysql84"
  }
}

# Multi-AZ RDS MySQL
resource "aws_db_instance" "mysql" {
  identifier     = "evershop-mysql-lab"
  engine         = "mysql"
  engine_version = var.db_engine_version
  instance_class = var.db_instance_class

  db_name  = "evershop"
  username = "evershop_admin"
  port     = 3306

  allocated_storage                   = var.db_allocated_storage
  storage_type                        = "gp3"
  storage_encrypted                   = true
  multi_az                            = false
  publicly_accessible                 = false
  iam_database_authentication_enabled = true

  manage_master_user_password = true

  db_subnet_group_name   = aws_db_subnet_group.mysql.name
  vpc_security_group_ids = [aws_security_group.db.id]
  parameter_group_name   = aws_db_parameter_group.mysql.name

  backup_retention_period = var.db_backup_retention_period

  maintenance_window = "sun:19:00-sun:20:00"

  auto_minor_version_upgrade = false
  apply_immediately          = false

  copy_tags_to_snapshot = true

  deletion_protection = true
  skip_final_snapshot = false

  final_snapshot_identifier = "evershop-mysql-final-20261128"

  tags = {
    Name = "${var.project_name}-mysql"
    Tier = "database"
  }
}

# IAM authentication policy for future ECS application role
resource "aws_iam_policy" "rds_connect" {
  name        = "${var.project_name}-rds-connect"
  description = "Allow Evershop application IAM database authentication"

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Sid    = "ConnectToEvershopDatabase"
        Effect = "Allow"
        Action = ["rds-db:connect"]

        Resource = "arn:aws:rds-db:${var.aws_region}:${data.aws_caller_identity.current.account_id}:dbuser:${aws_db_instance.mysql.resource_id}/evershop_app"
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-rds-connect"
  }
}

# Outputs
output "rds_endpoint" {
  description = "RDS endpoint including port"
  value       = aws_db_instance.mysql.endpoint
}

output "rds_address" {
  description = "RDS DNS hostname"
  value       = aws_db_instance.mysql.address
}

output "rds_port" {
  value = aws_db_instance.mysql.port
}

output "rds_resource_id" {
  description = "RDS resource ID for IAM authentication"
  value       = aws_db_instance.mysql.resource_id
}

output "rds_master_secret_arn" {
  description = "RDS-managed master secret ARN"
  value       = aws_db_instance.mysql.master_user_secret[0].secret_arn
}

output "rds_iam_connect_policy_arn" {
  description = "IAM connection policy for ECS"
  value       = aws_iam_policy.rds_connect.arn
}


