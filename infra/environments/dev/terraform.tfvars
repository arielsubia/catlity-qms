aws_region         = "us-east-1"
environment        = "dev"
project_name       = "catlity-qms"
vpc_cidr           = "10.0.0.0/16"
budget_alert_email = "arielmsubia@gmail.com"
ses_sender_email   = "arielmsubia@gmail.com"

# Public DNS of the running Fargate task. Update this when that task is replaced.
api_origin_domain = "ec2-34-205-55-26.compute-1.amazonaws.com"

# db_username and db_password should be provided via:
# - Environment variables: TF_VAR_db_username, TF_VAR_db_password
# - Or via -var flag at plan/apply time
# NEVER commit credentials to version control
