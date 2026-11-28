variable "project_name" { type = string }
variable "vpc_id" { type = string }
variable "db_subnet_ids" { type = list(string) }
variable "app_security_group_id" { type = string }
variable "tags" {
  type    = map(string)
  default = {}
}

resource "aws_db_subnet_group" "pg" {
  name        = "${var.project_name}-pg-subnets"
  description = "Isolated database subnets for EverShop PostgreSQL"
  subnet_ids  = var.db_subnet_ids
  tags        = var.tags
}

resource "aws_security_group" "pg" {
  name        = "${var.project_name}-pg-sg"
  description = "PostgreSQL access from ECS application tier only"
  vpc_id      = var.vpc_id

  ingress {
    description     = "PostgreSQL from app SG"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [var.app_security_group_id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = var.tags
}

resource "aws_db_parameter_group" "pg" {
  name        = "${var.project_name}-pg15"
  family      = "postgres15"
  description = "EverShop PostgreSQL 15 TLS enforcement"

  parameter {
    name  = "rds.force_ssl"
    value = "1"
  }
  tags = var.tags
}

resource "aws_db_instance" "pg" {
  identifier                  = "evershop-pg-lab"
  engine                      = "postgres"
  engine_version              = "15"
  instance_class              = "db.t4g.micro"
  db_name                     = "evershop"
  username                    = "evershop_pg_admin"
  port                        = 5432
  allocated_storage           = 20
  storage_type                = "gp3"
  storage_encrypted           = true
  multi_az                    = false
  publicly_accessible         = false
  manage_master_user_password = true
  db_subnet_group_name        = aws_db_subnet_group.pg.name
  vpc_security_group_ids      = [aws_security_group.pg.id]
  parameter_group_name        = aws_db_parameter_group.pg.name
  backup_retention_period     = 1
  skip_final_snapshot         = true
  deletion_protection         = false
  tags                        = merge(var.tags, { Tier = "database", App = "evershop" })
}

resource "aws_ssm_parameter" "pg_host" {
  name  = "/${var.project_name}/pg/host"
  type  = "String"
  value = aws_db_instance.pg.address
  tags  = var.tags
}

resource "aws_ssm_parameter" "pg_db" {
  name  = "/${var.project_name}/pg/db"
  type  = "String"
  value = aws_db_instance.pg.db_name
  tags  = var.tags
}

resource "aws_ssm_parameter" "pg_secret_arn" {
  name  = "/${var.project_name}/pg/secret_arn"
  type  = "String"
  value = aws_db_instance.pg.master_user_secret[0].secret_arn
  tags  = var.tags
}

output "pg_endpoint" { value = aws_db_instance.pg.endpoint }
output "pg_address" { value = aws_db_instance.pg.address }
output "pg_secret_arn" { value = aws_db_instance.pg.master_user_secret[0].secret_arn }
output "pg_security_group_id" { value = aws_security_group.pg.id }
