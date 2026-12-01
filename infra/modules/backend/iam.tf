locals {
  ecr_arn       = "arn:aws:ecr:${var.aws_region}:${local.account_id}:repository/${local.repository_name}"
  cluster_arn   = "arn:aws:ecs:${var.aws_region}:${local.account_id}:cluster/${local.cluster_name}"
  service_arn   = "arn:aws:ecs:${var.aws_region}:${local.account_id}:service/${local.cluster_name}/${local.service_name}"
  instance_arn  = "arn:aws:ecs:${var.aws_region}:${local.account_id}:container-instance/${local.cluster_name}/*"
  task_arn      = "arn:aws:ecs:${var.aws_region}:${local.account_id}:task/${local.cluster_name}/*"
  log_group_arn = "arn:aws:logs:${var.aws_region}:${local.account_id}:log-group:${local.log_group_name}"
  log_write_arn = "arn:aws:logs:${var.aws_region}:${local.account_id}:log-group:${local.log_group_name}:*"

  evidence_bucket_name      = "${var.project_name}-${var.environment}-evidence"
  evidence_table_name       = "${var.project_name}-${var.environment}-evidence"
  notifications_table_name  = "${var.project_name}-${var.environment}-notifications"
  evidence_bucket_arn       = "arn:aws:s3:::${local.evidence_bucket_name}"
  evidence_table_arn        = "arn:aws:dynamodb:${var.aws_region}:${local.account_id}:table/${local.evidence_table_name}"
  notifications_table_arn   = "arn:aws:dynamodb:${var.aws_region}:${local.account_id}:table/${local.notifications_table_name}"
  ses_identity_arn          = "arn:aws:ses:${var.aws_region}:${local.account_id}:identity/arielmsubia@gmail.com"
  ses_configuration_set_arn = "arn:aws:ses:${var.aws_region}:${local.account_id}:configuration-set/${var.project_name}-${var.environment}-notifications"
  ses_template_arns = [
    "arn:aws:ses:${var.aws_region}:${local.account_id}:template/finding-assigned",
    "arn:aws:ses:${var.aws_region}:${local.account_id}:template/corrective-action-overdue",
  ]
  knowledge_base_arns = [
    for id in values(var.knowledge_base_ids) :
    "arn:aws:bedrock:${var.aws_region}:${local.account_id}:knowledge-base/${id}"
  ]
  database_url_parameter_name = "/${var.project_name}/${var.environment}/database-url"
  database_url_parameter_arn  = "arn:aws:ssm:${var.aws_region}:${local.account_id}:parameter${local.database_url_parameter_name}"
}

# --- Task execution: pull the image and write logs ---

resource "aws_iam_role" "execution" {
  name = "${var.project_name}-${var.environment}-backend-execution"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { Service = "ecs-tasks.amazonaws.com" }
        Action    = "sts:AssumeRole"
      }
    ]
  })

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-backend-execution"
  })
}

resource "aws_iam_role_policy" "execution" {
  name = "${var.project_name}-${var.environment}-backend-execution"
  role = aws_iam_role.execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "EcrAuth"
        Effect   = "Allow"
        Action   = ["ecr:GetAuthorizationToken"]
        Resource = "*"
      },
      {
        Sid    = "EcrPull"
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage",
        ]
        Resource = local.ecr_arn
      },
      {
        Sid    = "Logs"
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
        ]
        Resource = local.log_write_arn
      },
      {
        Sid      = "ReadDatabaseUrl"
        Effect   = "Allow"
        Action   = ["ssm:GetParameter", "ssm:GetParameters"]
        Resource = local.database_url_parameter_arn
      },
      {
        Sid      = "DecryptDatabaseUrl"
        Effect   = "Allow"
        Action   = ["kms:Decrypt"]
        Resource = "*"
        Condition = {
          StringEquals = {
            "kms:ViaService" = "ssm.${var.aws_region}.amazonaws.com"
          }
        }
      }
    ]
  })
}

# The evidence bucket policy already names this role.
resource "aws_iam_role" "task" {
  name = "${var.project_name}-${var.environment}-backend-task"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { Service = "ecs-tasks.amazonaws.com" }
        Action    = "sts:AssumeRole"
      }
    ]
  })

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-backend-task"
  })
}

# The evidence bucket policy already names this role. These actions are the
# ones the running API calls. QuickSight and the onboarding harness stay out.
resource "aws_iam_role_policy" "task" {
  name = "${var.project_name}-${var.environment}-backend-task"
  role = aws_iam_role.task.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "EvidenceObjects"
        Effect   = "Allow"
        Action   = ["s3:PutObject", "s3:GetObject"]
        Resource = "${local.evidence_bucket_arn}/*"
      },
      {
        Sid      = "EvidenceRows"
        Effect   = "Allow"
        Action   = ["dynamodb:PutItem", "dynamodb:GetItem", "dynamodb:UpdateItem"]
        Resource = local.evidence_table_arn
      },
      {
        Sid      = "NotificationRows"
        Effect   = "Allow"
        Action   = ["dynamodb:PutItem", "dynamodb:Query", "dynamodb:UpdateItem"]
        Resource = local.notifications_table_arn
      },
      {
        Sid    = "SendNotificationMail"
        Effect = "Allow"
        Action = ["ses:SendTemplatedEmail"]
        Resource = concat(
          [local.ses_identity_arn, local.ses_configuration_set_arn],
          local.ses_template_arns,
        )
      },
      {
        Sid      = "ReadKnowledgeBases"
        Effect   = "Allow"
        Action   = ["bedrock:Retrieve"]
        Resource = local.knowledge_base_arns
      },
      {
        Sid    = "InvokeReportAndNormative"
        Effect = "Allow"
        Action = [
          "bedrock-agentcore:InvokeHarness",
          "bedrock-agentcore:InvokeAgentRuntime",
        ]
        Resource = [var.normative_harness_arn, var.report_harness_arn]
      },
      {
        Sid    = "CreateTenantUsers"
        Effect = "Allow"
        Action = [
          "cognito-idp:AdminCreateUser",
          "cognito-idp:AdminSetUserPassword",
          "cognito-idp:AdminAddUserToGroup",
        ]
        Resource = var.cognito_user_pool_arn
      },
      {
        Sid    = "ExecIntoTheTask"
        Effect = "Allow"
        Action = [
          "ssmmessages:CreateControlChannel",
          "ssmmessages:CreateDataChannel",
          "ssmmessages:OpenControlChannel",
          "ssmmessages:OpenDataChannel",
        ]
        Resource = "*"
      }
    ]
  })
}

# --- GitHub Actions, main branch only ---

resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]

  # AWS still stores a thumbprint. GitHub publishes these two for this issuer.
  thumbprint_list = [
    "6938fd4d98bab03faadb97b34396831e3780aea1",
    "1c58a3a8518e8759bf075b76b750d4f2df264fcd",
  ]

  tags = merge(var.tags, {
    Name = "${var.project_name}-github-oidc"
  })
}

resource "aws_iam_role" "github_deploy" {
  name = "${var.project_name}-${var.environment}-github-backend-deploy"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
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
    Name = "${var.project_name}-${var.environment}-github-backend-deploy"
  })
}

resource "aws_iam_role_policy" "github_deploy" {
  name = "${var.project_name}-${var.environment}-github-backend-deploy"
  role = aws_iam_role.github_deploy.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "EcrAuth"
        Effect   = "Allow"
        Action   = ["ecr:GetAuthorizationToken"]
        Resource = "*"
      },
      {
        Sid    = "EcrPush"
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload",
          "ecr:PutImage",
          "ecr:BatchGetImage",
          "ecr:GetDownloadUrlForLayer",
        ]
        Resource = local.ecr_arn
      },
      {
        Sid    = "EcsDeploy"
        Effect = "Allow"
        Action = [
          "ecs:UpdateService",
          "ecs:DescribeServices",
        ]
        Resource = local.service_arn
      },
      {
        Sid    = "EcsReadTasks"
        Effect = "Allow"
        Action = [
          "ecs:ListTasks",
          "ecs:DescribeTasks",
        ]
        Resource = [
          local.cluster_arn,
          local.instance_arn,
          local.task_arn,
        ]
      },
      {
        Sid      = "ReadTaskAddress"
        Effect   = "Allow"
        Action   = ["ec2:DescribeNetworkInterfaces"]
        Resource = "*"
      },
      {
        Sid      = "PassTaskRoles"
        Effect   = "Allow"
        Action   = ["iam:PassRole"]
        Resource = [aws_iam_role.execution.arn, aws_iam_role.task.arn]
        Condition = {
          StringEquals = {
            "iam:PassedToService" = "ecs-tasks.amazonaws.com"
          }
        }
      }
    ]
  })
}

# --- devops-ariel is already at the managed-policy limit, so this is a group ---

resource "aws_iam_group" "deploy" {
  name = "${var.project_name}-backend-deploy"
}

resource "aws_iam_group_policy" "deploy" {
  name  = "${var.project_name}-backend-deploy"
  group = aws_iam_group.deploy.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Networking"
        Effect = "Allow"
        Action = [
          "ec2:DescribeAvailabilityZones",
          "ec2:DescribeAccountAttributes",
          "ec2:DescribeVpcs",
          "ec2:DescribeVpcAttribute",
          "ec2:DescribeSubnets",
          "ec2:DescribeInternetGateways",
          "ec2:DescribeRouteTables",
          "ec2:DescribeSecurityGroups",
          "ec2:DescribeSecurityGroupRules",
          "ec2:DescribeNetworkInterfaces",
          "ec2:DescribeAddresses",
          "ec2:DescribeTags",
          "ec2:CreateVpc",
          "ec2:DeleteVpc",
          "ec2:ModifyVpcAttribute",
          "ec2:CreateSubnet",
          "ec2:DeleteSubnet",
          "ec2:ModifySubnetAttribute",
          "ec2:CreateInternetGateway",
          "ec2:DeleteInternetGateway",
          "ec2:AttachInternetGateway",
          "ec2:DetachInternetGateway",
          "ec2:CreateRouteTable",
          "ec2:DeleteRouteTable",
          "ec2:CreateRoute",
          "ec2:DeleteRoute",
          "ec2:AssociateRouteTable",
          "ec2:DisassociateRouteTable",
          "ec2:CreateSecurityGroup",
          "ec2:DeleteSecurityGroup",
          "ec2:AuthorizeSecurityGroupIngress",
          "ec2:AuthorizeSecurityGroupEgress",
          "ec2:RevokeSecurityGroupIngress",
          "ec2:RevokeSecurityGroupEgress",
          "ec2:CreateTags",
          "ec2:DeleteTags",
        ]
        Resource = "*"
      },
      {
        Sid      = "EcrAuth"
        Effect   = "Allow"
        Action   = ["ecr:GetAuthorizationToken"]
        Resource = "*"
      },
      {
        Sid    = "EcrRepository"
        Effect = "Allow"
        Action = [
          "ecr:CreateRepository",
          "ecr:DeleteRepository",
          "ecr:DescribeRepositories",
          "ecr:ListTagsForResource",
          "ecr:TagResource",
          "ecr:UntagResource",
          "ecr:PutLifecyclePolicy",
          "ecr:GetLifecyclePolicy",
          "ecr:DeleteLifecyclePolicy",
          "ecr:PutImageScanningConfiguration",
          "ecr:PutImageTagMutability",
          "ecr:DescribeImages",
          "ecr:ListImages",
          "ecr:BatchCheckLayerAvailability",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload",
          "ecr:PutImage",
          "ecr:BatchGetImage",
          "ecr:BatchDeleteImage",
          "ecr:GetDownloadUrlForLayer",
        ]
        Resource = local.ecr_arn
      },
      {
        Sid    = "EcsCluster"
        Effect = "Allow"
        Action = [
          "ecs:CreateCluster",
          "ecs:DeleteCluster",
          "ecs:DescribeClusters",
          "ecs:UpdateCluster",
          "ecs:TagResource",
          "ecs:UntagResource",
          "ecs:ListTagsForResource",
          "ecs:PutClusterCapacityProviders",
        ]
        Resource = local.cluster_arn
      },
      {
        Sid    = "EcsService"
        Effect = "Allow"
        Action = [
          "ecs:CreateService",
          "ecs:UpdateService",
          "ecs:DeleteService",
          "ecs:DescribeServices",
          "ecs:TagResource",
        ]
        Resource = [
          local.cluster_arn,
          local.service_arn,
        ]
      },
      {
        # RegisterTaskDefinition does not accept a task ARN. Tagging the
        # definition uses TagResource on task-definition/family:*.
        Sid    = "EcsTaskDefinitions"
        Effect = "Allow"
        Action = [
          "ecs:RegisterTaskDefinition",
          "ecs:DeregisterTaskDefinition",
          "ecs:DescribeTaskDefinition",
          "ecs:ListTaskDefinitions",
          "ecs:TagResource",
          "ecs:UntagResource",
        ]
        Resource = "*"
      },
      {
        Sid    = "EcsRunningTasks"
        Effect = "Allow"
        Action = [
          "ecs:ListTasks",
          "ecs:DescribeTasks",
        ]
        Resource = [
          local.cluster_arn,
          local.instance_arn,
          local.task_arn,
        ]
      },
      {
        Sid      = "DescribeLogGroups"
        Effect   = "Allow"
        Action   = ["logs:DescribeLogGroups"]
        Resource = "*"
      },
      {
        Sid    = "Logs"
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:DeleteLogGroup",
          "logs:DescribeLogStreams",
          "logs:PutRetentionPolicy",
          "logs:GetLogEvents",
          "logs:FilterLogEvents",
          "logs:TagResource",
          "logs:ListTagsForResource",
        ]
        Resource = [
          local.log_group_arn,
          local.log_write_arn,
        ]
      }
    ]
  })
}

# Separate from the compute policy so that policy stays under the group size limit.
# This does not allow a NAT Gateway. The GitHub apply role keeps its own Deny.
resource "aws_iam_group_policy" "database" {
  name  = "${var.project_name}-backend-database"
  group = aws_iam_group.deploy.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "DevDatabase"
        Effect = "Allow"
        Action = [
          "rds:CreateDBInstance",
          "rds:DeleteDBInstance",
          "rds:ModifyDBInstance",
          "rds:DescribeDBInstances",
          "rds:AddTagsToResource",
          "rds:ListTagsForResource",
          "rds:RemoveTagsFromResource",
          "rds:CreateDBSubnetGroup",
          "rds:DeleteDBSubnetGroup",
          "rds:ModifyDBSubnetGroup",
          "rds:DescribeDBSubnetGroups",
        ]
        Resource = "*"
      },
      {
        Sid    = "DatabaseUrlParameter"
        Effect = "Allow"
        Action = [
          "ssm:PutParameter",
          "ssm:GetParameter",
          "ssm:DeleteParameter",
          "ssm:AddTagsToResource",
          "ssm:RemoveTagsFromResource",
          "ssm:ListTagsForResource",
        ]
        Resource = local.database_url_parameter_arn
      },
      {
        Sid      = "DescribeParameters"
        Effect   = "Allow"
        Action   = ["ssm:DescribeParameters"]
        Resource = "*"
      },
      {
        Sid      = "EncryptDatabaseUrl"
        Effect   = "Allow"
        Action   = ["kms:Decrypt", "kms:Encrypt", "kms:GenerateDataKey"]
        Resource = "*"
        Condition = {
          StringEquals = {
            "kms:ViaService" = "ssm.${var.aws_region}.amazonaws.com"
          }
        }
      },
      {
        Sid    = "RunMigrationAndSql"
        Effect = "Allow"
        Action = [
          "ecs:RunTask",
          "ecs:StopTask",
          "ecs:ExecuteCommand",
        ]
        Resource = [
          local.cluster_arn,
          local.task_arn,
          "arn:aws:ecs:${var.aws_region}:${local.account_id}:task-definition/${local.service_name}:*",
        ]
      },
      {
        Sid      = "PassTaskRoles"
        Effect   = "Allow"
        Action   = ["iam:PassRole"]
        Resource = [aws_iam_role.execution.arn, aws_iam_role.task.arn]
        Condition = {
          StringEquals = {
            "iam:PassedToService" = "ecs-tasks.amazonaws.com"
          }
        }
      }
    ]
  })
}

# The deploy group is already at the 5120-byte inline quota. This group has its own quota.
# The cost module tags its topic, so CreateTopic also needs sns:TagResource.
# Budgets has no resource ARN, so those two actions stay on *.
# IAM groups cannot be tagged.
resource "aws_iam_group" "budget" {
  name = "${var.project_name}-budget"
}

resource "aws_iam_group_policy" "budget" {
  name  = "${var.project_name}-budget"
  group = aws_iam_group.budget.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "BudgetAlertsTopic"
        Effect = "Allow"
        Action = [
          "sns:CreateTopic",
          "sns:DeleteTopic",
          "sns:GetTopicAttributes",
          "sns:SetTopicAttributes",
          "sns:TagResource",
          "sns:UntagResource",
          "sns:ListTagsForResource",
          "sns:Subscribe",
          "sns:Unsubscribe",
          "sns:GetSubscriptionAttributes",
          "sns:ListSubscriptionsByTopic",
        ]
        Resource = "arn:aws:sns:${var.aws_region}:${local.account_id}:${var.project_name}-${var.environment}-budget-alerts"
      },
      {
        Sid    = "MonthlyBudget"
        Effect = "Allow"
        Action = [
          "budgets:ModifyBudget",
          "budgets:ViewBudget",
          "budgets:TagResource",
          "budgets:UntagResource",
          "budgets:ListTagsForResource",
        ]
        Resource = "*"
      }
    ]
  })
}

resource "aws_iam_group_membership" "budget" {
  name  = "${var.project_name}-budget"
  users = [var.deployer_user_name]
  group = aws_iam_group.budget.name
}

resource "aws_iam_group_membership" "deploy" {
  name  = "${var.project_name}-backend-deploy"
  users = [var.deployer_user_name]
  group = aws_iam_group.deploy.name
}
