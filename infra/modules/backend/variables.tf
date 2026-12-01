variable "project_name" {
  description = "Project name for resource naming"
  type        = string
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
}

variable "aws_region" {
  description = "AWS region for the cluster, repository, and log group"
  type        = string
}

variable "public_subnet_ids" {
  description = "Public subnet IDs where the Fargate task receives a public IP"
  type        = list(string)
}

variable "ecs_security_group_id" {
  description = "Security group that allows TCP 8000 to the task"
  type        = string
}

variable "desired_count" {
  description = "Tasks to keep running. Zero stops Fargate and the public IPv4 charge."
  type        = number
}

variable "github_oidc_subject" {
  description = "Exact GitHub OIDC sub allowed to assume the deploy role. This repository uses immutable subjects, so the claim includes the owner id and the repository id."
  type        = string
}

variable "deployer_user_name" {
  description = "IAM user that applies the stack and joins the deploy group"
  type        = string
}

variable "cognito_user_pool_id" {
  description = "User Pool the API uses to check tokens and create users"
  type        = string
}

variable "cognito_app_client_id" {
  description = "App client id the API expects in the token audience"
  type        = string
}

variable "cognito_user_pool_arn" {
  description = "User Pool ARN for the task role's admin actions"
  type        = string
}

variable "app_public_url" {
  description = "Browser origin of the hosted frontend. The API allows it in CORS."
  type        = string
}

# These ids already exist. This module does not manage the harnesses or the knowledge bases.
variable "normative_harness_arn" {
  description = "ARN of the applied Normative Advisor harness"
  type        = string
  default     = "arn:aws:bedrock-agentcore:us-east-1:265751834002:harness/Normative_Advisor-CLJ73dVHYz"
}

variable "report_harness_arn" {
  description = "ARN of the applied Report Generator harness"
  type        = string
  default     = "arn:aws:bedrock-agentcore:us-east-1:265751834002:harness/Report_Generator-5fXUKujty7"
}

variable "knowledge_base_ids" {
  description = "Applied knowledge base ids, common plus each industry"
  type        = map(string)
  default = {
    common         = "OTQJ8TMBNI"
    automotive     = "QWONN58E2H"
    pharmaceutical = "DX3IVAFQ6K"
  }
}

variable "tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
}
