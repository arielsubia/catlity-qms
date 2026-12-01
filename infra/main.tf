module "networking" {
  source = "./modules/networking"

  vpc_cidr     = var.vpc_cidr
  project_name = var.project_name
  environment  = var.environment
  enable_nat   = var.enable_nat
  tags         = local.common_tags
}

module "backend" {
  source = "./modules/backend"

  project_name          = var.project_name
  environment           = var.environment
  aws_region            = var.aws_region
  public_subnet_ids     = module.networking.public_subnet_ids
  ecs_security_group_id = module.networking.ecs_security_group_id
  desired_count         = var.backend_desired_count
  github_oidc_subject   = var.github_oidc_subject
  deployer_user_name    = var.deployer_user_name
  cognito_user_pool_id  = module.cognito.user_pool_id
  cognito_app_client_id = module.cognito.app_client_id
  cognito_user_pool_arn = module.cognito.user_pool_arn
  app_public_url        = local.app_public_url
  tags                  = local.common_tags
}

module "frontend" {
  source = "./modules/frontend"

  project_name        = var.project_name
  environment         = var.environment
  domain_name         = var.frontend_domain_name
  acm_certificate_arn = var.frontend_acm_certificate_arn
  github_oidc_subject = var.github_oidc_subject
  deployer_user_name  = var.deployer_user_name
  api_origin_domain   = var.api_origin_domain
  tags                = local.common_tags
}

module "terraform_pipeline" {
  source = "./modules/terraform_pipeline"

  project_name             = var.project_name
  environment              = var.environment
  github_oidc_subject      = var.github_apply_oidc_subject
  github_plan_oidc_subject = var.github_plan_oidc_subject
  tags                     = local.common_tags
}

module "database" {
  source = "./modules/database"

  project_name          = var.project_name
  environment           = var.environment
  private_subnet_ids    = module.networking.private_subnet_ids
  rds_security_group_id = module.networking.rds_security_group_id
  instance_class        = "db.t3.micro"
  db_name               = "catlity_qms"
  db_username           = var.db_username
  db_password           = var.db_password
  tags                  = local.common_tags
}

module "cognito" {
  source = "./modules/cognito"

  project_name  = var.project_name
  environment   = var.environment
  callback_urls = var.cognito_callback_urls
  logout_urls   = var.cognito_logout_urls
  tags          = local.common_tags
}

module "cost" {
  source = "./modules/cost"

  project_name          = var.project_name
  environment           = var.environment
  monthly_budget_amount = "50"
  alert_email           = var.budget_alert_email
  tags                  = local.common_tags
}

module "evidence" {
  source = "./modules/evidence"

  project_name         = var.project_name
  environment          = var.environment
  cors_allowed_origins = ["http://localhost:5173", local.app_public_url]
  tags                 = local.common_tags
}

module "knowledge_base" {
  source = "./modules/knowledge_base"

  project_name = var.project_name
  environment  = var.environment
  tags         = local.common_tags
}

module "bedrock" {
  source = "./modules/bedrock"

  project_name              = var.project_name
  environment               = var.environment
  aws_region                = var.aws_region
  knowledge_base_bucket_arn = module.knowledge_base.bucket_arn
  tags                      = local.common_tags
}

module "notifications" {
  source = "./modules/notifications"

  project_name = var.project_name
  environment  = var.environment
  sender_email = var.ses_sender_email
  tags         = local.common_tags
}

module "quicksight" {
  source = "./modules/quicksight"

  project_name          = var.project_name
  environment           = var.environment
  notification_email    = var.ses_sender_email
  vpc_id                = module.networking.vpc_id
  private_subnet_ids    = module.networking.private_subnet_ids
  rds_security_group_id = module.networking.rds_security_group_id
  rds_host              = module.database.rds_endpoint
  rds_port              = module.database.rds_port
  rds_database          = module.database.rds_db_name
  db_username           = var.db_username
  db_password           = var.db_password
  tags                  = local.common_tags
}
