output "plan_role_arn" {
  description = "Role assumed by infra.yml on a pull request"
  value       = aws_iam_role.plan.arn
}

output "apply_role_arn" {
  description = "Role assumed by infra.yml on main, after the terraform-apply environment is approved"
  value       = aws_iam_role.apply.arn
}
