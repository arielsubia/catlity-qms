variable "project_name" {
  description = "Project name for resource naming"
  type        = string
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
}

variable "github_oidc_subject" {
  description = "Exact GitHub OIDC sub allowed to assume the apply role. With a GitHub environment this is the environment subject, not the branch ref."
  type        = string
}

variable "github_plan_oidc_subject" {
  description = "Exact GitHub OIDC sub allowed to plan from a pull request. Immutable subjects include the owner id and the repository id."
  type        = string
}

variable "state_bucket" {
  description = "S3 bucket that stores this stack's Terraform state. The backend block in providers.tf uses the same name."
  type        = string
  default     = "catlity-qms-terraform-state"
}

variable "state_key_prefix" {
  description = "Prefix of the state object inside state_bucket. The lock file lives next to that object."
  type        = string
  default     = "infra"
}

variable "tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
}
