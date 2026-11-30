data "aws_caller_identity" "current" {}

# Created by module.backend. A second provider for the same issuer is rejected.
data "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
}

locals {
  account_id      = data.aws_caller_identity.current.account_id
  state_bucket    = var.state_bucket
  state_prefix    = var.state_key_prefix
  bucket_arn      = "arn:aws:s3:::${local.state_bucket}"
  state_arn       = "${local.bucket_arn}/${local.state_prefix}/*"
  plan_role_name  = "${var.project_name}-${var.environment}-github-terraform-plan"
  apply_role_name = "${var.project_name}-${var.environment}-github-terraform-apply"
  plan_role_arn   = "arn:aws:iam::${local.account_id}:role/${local.plan_role_name}"
  apply_role_arn  = "arn:aws:iam::${local.account_id}:role/${local.apply_role_name}"
  read_only_arn   = "arn:aws:iam::aws:policy/ReadOnlyAccess"

  # Wins over any later allow on the same role. The allow list below is already
  # narrower than this. These actions are the creates this pipeline must not perform.
  deny_costly_changes = {
    Sid    = "DenyCostlyChanges"
    Effect = "Deny"
    Action = [
      "ec2:CreateNatGateway",
      "ec2:AllocateAddress",
      "rds:CreateDBInstance",
      "rds:CreateDBSubnetGroup",
      "budgets:ModifyBudget",
      "quicksight:CreateAccountSubscription",
      "cognito-idp:CreateUserPool",
      "cognito-idp:UpdateUserPool",
      "cognito-idp:DeleteUserPool",
      "bedrock:CreateKnowledgeBase",
      "bedrock:DeleteKnowledgeBase",
    ]
    Resource = "*"
  }
}

# --- Plan: a pull request can read the account and lock the state ---

resource "aws_iam_role" "plan" {
  name = local.plan_role_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { Federated = data.aws_iam_openid_connect_provider.github.arn }
        Action    = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
            "token.actions.githubusercontent.com:sub" = var.github_plan_oidc_subject
          }
        }
      }
    ]
  })

  tags = merge(var.tags, {
    Name = local.plan_role_name
  })
}

# ReadOnlyAccess cannot create a NAT Gateway, an RDS instance, a budget, or a
# QuickSight subscription. The inline policy adds only the state lock writes.
resource "aws_iam_role_policy_attachment" "plan_read" {
  role       = aws_iam_role.plan.name
  policy_arn = local.read_only_arn
}

resource "aws_iam_role_policy" "plan" {
  name = local.plan_role_name
  role = aws_iam_role.plan.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "StateBucket"
        Effect = "Allow"
        Action = [
          "s3:GetBucketLocation",
          "s3:GetBucketVersioning",
          "s3:ListBucket",
        ]
        Resource = local.bucket_arn
      },
      {
        Sid    = "StateObject"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
        ]
        Resource = local.state_arn
      },
      local.deny_costly_changes,
    ]
  })
}

# --- Apply: main, and only this module ---

resource "aws_iam_role" "apply" {
  name = local.apply_role_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { Federated = data.aws_iam_openid_connect_provider.github.arn }
        Action    = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
            "token.actions.githubusercontent.com:sub" = var.github_oidc_subject
          }
        }
      }
    ]
  })

  tags = merge(var.tags, {
    Name = local.apply_role_name
  })
}

resource "aws_iam_role_policy" "apply" {
  name = local.apply_role_name
  role = aws_iam_role.apply.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "StateBucket"
        Effect = "Allow"
        Action = [
          "s3:GetBucketLocation",
          "s3:GetBucketVersioning",
          "s3:ListBucket",
        ]
        Resource = local.bucket_arn
      },
      {
        Sid    = "StateObject"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
        ]
        Resource = local.state_arn
      },
      {
        # Lookup of the provider module.backend already created.
        Sid    = "ReadOidcProvider"
        Effect = "Allow"
        Action = [
          "iam:GetOpenIDConnectProvider",
          "iam:ListOpenIDConnectProviders",
        ]
        Resource = "*"
      },
      {
        Sid    = "ManageTheseRoles"
        Effect = "Allow"
        Action = [
          "iam:GetRole",
          "iam:CreateRole",
          "iam:DeleteRole",
          "iam:UpdateRole",
          "iam:UpdateAssumeRolePolicy",
          "iam:TagRole",
          "iam:UntagRole",
          "iam:ListRolePolicies",
          "iam:GetRolePolicy",
          "iam:PutRolePolicy",
          "iam:DeleteRolePolicy",
          "iam:ListAttachedRolePolicies",
          "iam:ListInstanceProfilesForRole",
          "iam:AttachRolePolicy",
          "iam:DetachRolePolicy",
        ]
        Resource = [
          local.plan_role_arn,
          local.apply_role_arn,
        ]
      },
      {
        # AttachRolePolicy is authorized on the role and on the managed policy.
        Sid      = "AttachReadOnly"
        Effect   = "Allow"
        Action   = ["iam:GetPolicy", "iam:GetPolicyVersion", "iam:AttachRolePolicy", "iam:DetachRolePolicy"]
        Resource = local.read_only_arn
      },
      local.deny_costly_changes,
    ]
  })
}
