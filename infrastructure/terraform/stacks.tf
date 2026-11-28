module "database_iam" {
  source                 = "./modules/database_iam"
  project_name           = var.project_name
  rds_connect_policy_arn = aws_iam_policy.rds_connect.arn
  db_endpoint            = aws_db_instance.mysql.address
  db_name                = aws_db_instance.mysql.db_name
  app_subnet_ids         = [aws_subnet.app_a.id, aws_subnet.app_b.id]
  app_security_group_id  = aws_security_group.app.id
  secret_arn             = "arn:aws:secretsmanager:${var.aws_region}:${data.aws_caller_identity.current.account_id}:secret:rds!db-fa2ec776-463e-4af5-98dc-5fd82cafa975-RTCBUj"
  tags                   = { Project = var.project_name, ManagedBy = "Terraform" }
}

module "alb" {
  source                = "./modules/alb"
  project_name          = var.project_name
  vpc_id                = aws_vpc.main.id
  public_subnet_ids     = [aws_subnet.public_a.id, aws_subnet.public_b.id]
  alb_security_group_id = aws_security_group.alb.id
  tags                  = { Project = var.project_name, ManagedBy = "Terraform" }
}

module "ecr_ecs" {
  source                      = "./modules/ecr_ecs"
  project_name                = var.project_name
  region                      = var.aws_region
  ecs_task_execution_role_arn = module.database_iam.ecs_task_execution_role_arn
  ecs_app_role_arn            = module.database_iam.ecs_app_role_arn
  blue_tg_arn                 = module.alb.blue_tg_arn
  green_tg_arn                = module.alb.green_tg_arn
  prod_listener_rule_arn      = module.alb.prod_listener_rule_arn
  db_host_ssm_arn             = module.database_iam.db_host_ssm_arn
  pg_host_ssm_arn             = "arn:aws:ssm:${var.aws_region}:${data.aws_caller_identity.current.account_id}:parameter/${var.project_name}/pg/host"
  pg_db_ssm_arn               = "arn:aws:ssm:${var.aws_region}:${data.aws_caller_identity.current.account_id}:parameter/${var.project_name}/pg/db"
  pg_secret_arn               = module.postgres_rds.pg_secret_arn
  alb_dns_name                = module.alb.alb_dns_name
  tags                        = { Project = var.project_name, ManagedBy = "Terraform" }
}

module "cicd" {
  source              = "./modules/cicd"
  project_name        = var.project_name
  region              = var.aws_region
  account_id          = data.aws_caller_identity.current.account_id
  ecr_repository_name = module.ecr_ecs.ecr_repository_name
  ecs_cluster_name    = module.ecr_ecs.ecs_cluster_name
  ecs_service_name    = module.ecr_ecs.ecs_service_name
  http_listener_arn   = module.alb.http_listener_arn
  blue_tg_name        = module.alb.blue_tg_name
  green_tg_name       = module.alb.green_tg_name
  tags                = { Project = var.project_name, ManagedBy = "Terraform" }
}

module "s3_images" {
  source       = "./modules/s3_images"
  project_name = var.project_name
  account_id   = data.aws_caller_identity.current.account_id
  tags         = { Project = var.project_name, ManagedBy = "Terraform" }
}

module "autoscaling" {
  source                   = "./modules/autoscaling"
  project_name             = var.project_name
  app_subnet_ids           = [aws_subnet.app_a.id, aws_subnet.app_b.id]
  app_security_group_id    = aws_security_group.app.id
  ecs_instance_profile_arn = module.database_iam.ecs_instance_profile_arn
  ecs_cluster_name         = module.ecr_ecs.ecs_cluster_name
  alb_arn_suffix           = module.alb.alb_arn_suffix
  blue_tg_arn              = module.alb.blue_tg_arn
  blue_tg_arn_suffix       = module.alb.blue_tg_arn_suffix
  tags                     = { Project = var.project_name, ManagedBy = "Terraform" }
}

module "dns_waf" {
  source       = "./modules/dns_waf"
  project_name = var.project_name
  account_id   = data.aws_caller_identity.current.account_id
  alb_arn      = module.alb.alb_arn
  tags         = { Project = var.project_name, ManagedBy = "Terraform" }
}

module "cloudfront" {
  source                        = "./modules/cloudfront"
  project_name                  = var.project_name
  images_bucket_id              = module.s3_images.images_bucket_id
  images_bucket_arn             = module.s3_images.images_bucket_arn
  images_bucket_regional_domain = module.s3_images.images_bucket_regional_domain
  tags                          = { Project = var.project_name, ManagedBy = "Terraform" }
}



module "postgres_rds" {
  source                = "./modules/postgres_rds"
  project_name          = var.project_name
  vpc_id                = aws_vpc.main.id
  db_subnet_ids         = [aws_subnet.db_a.id, aws_subnet.db_b.id]
  app_security_group_id = aws_security_group.app.id
  tags                  = { Project = var.project_name, ManagedBy = "Terraform" }
}
