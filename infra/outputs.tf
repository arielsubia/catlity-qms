output "vpc_id" {
  description = "ID of the VPC"
  value       = module.networking.vpc_id
}

output "public_subnet_ids" {
  description = "IDs of public subnets"
  value       = module.networking.public_subnet_ids
}

output "private_subnet_ids" {
  description = "IDs of private subnets"
  value       = module.networking.private_subnet_ids
}

output "rds_endpoint" {
  description = "RDS instance endpoint"
  value       = module.database.rds_endpoint
}

output "rds_port" {
  description = "RDS instance port"
  value       = module.database.rds_port
}

output "budget_sns_topic_arn" {
  description = "ARN of the SNS topic for budget alerts"
  value       = module.cost.sns_topic_arn
}

output "cognito_user_pool_id" {
  description = "ID of the Cognito User Pool"
  value       = module.cognito.user_pool_id
}

output "cognito_app_client_id" {
  description = "ID of the Cognito frontend app client"
  value       = module.cognito.app_client_id
}

output "cognito_issuer_url" {
  description = "OpenID Connect issuer URL for JWT validation"
  value       = module.cognito.issuer_url
}

output "evidence_bucket_name" {
  description = "Name of the evidence S3 bucket"
  value       = module.evidence.bucket_name
}

output "evidence_bucket_arn" {
  description = "ARN of the evidence S3 bucket"
  value       = module.evidence.bucket_arn
}

output "evidence_table_name" {
  description = "Name of the evidence DynamoDB table"
  value       = module.evidence.table_name
}

output "evidence_table_arn" {
  description = "ARN of the evidence DynamoDB table"
  value       = module.evidence.table_arn
}

output "evidence_backend_task_role_arn" {
  description = "ARN of the ECS task role created by module.backend"
  value       = module.evidence.backend_task_role_arn
}

output "knowledge_base_bucket_name" {
  description = "Name of the normative knowledge base S3 bucket"
  value       = module.knowledge_base.bucket_name
}

output "knowledge_base_bucket_arn" {
  description = "ARN of the normative knowledge base S3 bucket"
  value       = module.knowledge_base.bucket_arn
}

output "knowledge_base_prefixes" {
  description = "S3 prefixes that hold the normative reference documents"
  value       = module.knowledge_base.prefixes
}

output "knowledge_base_bedrock_role_arn" {
  description = "ARN of the Bedrock knowledge base role created by module.bedrock"
  value       = module.bedrock.kb_role_arn
}

output "bedrock_agent_role_arn" {
  description = "ARN of the AgentCore harness execution role"
  value       = module.bedrock.agent_role_arn
}

output "bedrock_gateway_id" {
  description = "Id of the study-note retrieval gateway"
  value       = module.bedrock.gateway_id
}

output "bedrock_vector_bucket_name" {
  description = "Name of the S3 Vectors bucket"
  value       = module.bedrock.vector_bucket_name
}

output "bedrock_knowledge_base_ids" {
  description = "Bedrock knowledge base ids keyed by corpus"
  value       = module.bedrock.knowledge_base_ids
}

output "bedrock_data_source_ids" {
  description = "Bedrock data source ids keyed by corpus"
  value       = module.bedrock.data_source_ids
}

output "bedrock_harness_id" {
  description = "Id of the Normative Advisor harness"
  value       = module.bedrock.harness_id
}

output "bedrock_harness_arn" {
  description = "ARN of the Normative Advisor harness"
  value       = module.bedrock.harness_arn
}

output "bedrock_report_harness_id" {
  description = "Id of the Report Generator harness"
  value       = module.bedrock.report_harness_id
}

output "bedrock_report_harness_arn" {
  description = "ARN of the Report Generator harness"
  value       = module.bedrock.report_harness_arn
}

output "bedrock_onboarding_harness_id" {
  description = "Id of the Onboarding Assistant harness"
  value       = module.bedrock.onboarding_harness_id
}

output "bedrock_onboarding_harness_arn" {
  description = "ARN of the Onboarding Assistant harness"
  value       = module.bedrock.onboarding_harness_arn
}

output "bedrock_onboarding_gateway_id" {
  description = "Id of the onboarding action-group gateway"
  value       = module.bedrock.onboarding_gateway_id
}

output "bedrock_onboarding_function_names" {
  description = "Onboarding action Lambdas keyed by tool name"
  value       = module.bedrock.onboarding_function_names
}

output "notifications_sender_email" {
  description = "Sandbox SES sender. Verification stays pending until that inbox confirms the address."
  value       = module.notifications.sender_email
}

output "notifications_configuration_set_name" {
  description = "SES configuration set that publishes delivery events"
  value       = module.notifications.configuration_set_name
}

output "notifications_topic_arn" {
  description = "ARN of the SNS topic for SES notification events"
  value       = module.notifications.topic_arn
}

output "notifications_finding_assigned_template_name" {
  description = "SES template name for an assigned finding"
  value       = module.notifications.finding_assigned_template_name
}

output "notifications_corrective_action_overdue_template_name" {
  description = "SES template name for an overdue corrective action"
  value       = module.notifications.corrective_action_overdue_template_name
}

output "notifications_table_name" {
  description = "Name of the notification history DynamoDB table"
  value       = module.notifications.table_name
}

output "notifications_table_arn" {
  description = "ARN of the notification history DynamoDB table"
  value       = module.notifications.table_arn
}

output "notifications_delivery_function_name" {
  description = "Lambda subscribed to the SES notification topic"
  value       = module.notifications.delivery_function_name
}

output "quicksight_account_name" {
  description = "QuickSight account name. The IAM user who applies module.quicksight becomes the admin."
  value       = module.quicksight.account_name
}

output "quicksight_data_source_id" {
  description = "QuickSight data source connected to RDS PostgreSQL"
  value       = module.quicksight.data_source_id
}

output "quicksight_compliance_data_set_id" {
  description = "SPICE dataset of audits and findings, filtered by tenant_id"
  value       = module.quicksight.compliance_data_set_id
}

output "quicksight_refresh_schedule_id" {
  description = "Daily full refresh of the compliance dataset"
  value       = module.quicksight.refresh_schedule_id
}

output "quicksight_dashboard_id" {
  description = "QuickSight dashboard of compliance KPIs"
  value       = module.quicksight.dashboard_id
}

output "backend_ecr_repository_url" {
  description = "URL of the backend ECR repository"
  value       = module.backend.ecr_repository_url
}

output "backend_cluster_name" {
  description = "ECS cluster that runs the backend"
  value       = module.backend.cluster_name
}

output "backend_service_name" {
  description = "ECS service that runs the backend"
  value       = module.backend.service_name
}

output "backend_github_deploy_role_arn" {
  description = "Role assumed by the backend deploy workflow on main"
  value       = module.backend.github_deploy_role_arn
}

output "backend_log_group_name" {
  description = "CloudWatch log group for the backend task"
  value       = module.backend.log_group_name
}

output "frontend_bucket_name" {
  description = "Private S3 bucket that stores the frontend build"
  value       = module.frontend.bucket_name
}

output "frontend_distribution_id" {
  description = "CloudFront distribution that serves the frontend"
  value       = module.frontend.distribution_id
}

output "frontend_distribution_domain_name" {
  description = "CloudFront hostname for the frontend"
  value       = module.frontend.distribution_domain_name
}

output "frontend_github_deploy_role_arn" {
  description = "Role assumed by the frontend deploy workflow on main"
  value       = module.frontend.github_deploy_role_arn
}

output "terraform_plan_role_arn" {
  description = "Role assumed by infra.yml on a pull request"
  value       = module.terraform_pipeline.plan_role_arn
}

output "terraform_apply_role_arn" {
  description = "Role assumed by infra.yml on main after the terraform-apply environment is approved"
  value       = module.terraform_pipeline.apply_role_arn
}
