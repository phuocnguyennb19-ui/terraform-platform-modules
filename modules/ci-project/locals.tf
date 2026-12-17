locals {
  # Every resource of the application starts with this; target group names may be cut (platform/alb.tf).
  prefix              = "${var.environment_short}-${var.project}"
  target_group_prefix = substr("${local.prefix}-", 0, 23)

  arn       = "${var.region}:${var.account_id}"
  state_arn = "arn:aws:s3:::${var.state_bucket}"
  # TF_STATE_KEY of devops-ci-template.
  state_key = "gitlab-${var.gitlab_project_id}/${var.environment}/terraform.tfstate"

  own_role     = "arn:aws:iam::${var.account_id}:role/${local.prefix}-*"
  boundary_arn = "arn:aws:iam::${var.account_id}:policy/ci/${local.prefix}-boundary-policy"
  own_tag      = { StringEquals = { "aws:ResourceTag/Project" = var.project } }

  trust_statement = {
    Effect    = "Allow"
    Action    = "sts:AssumeRoleWithWebIdentity"
    Principal = { Federated = var.oidc_provider_arn }
    Condition = {
      StringEquals = { "${var.oidc_provider_host}:aud" = "sts.amazonaws.com" }
      StringLike = {
        "${var.oidc_provider_host}:sub" = [
          for r in var.refs :
          "project_path:${var.gitlab_project_path}:ref_type:${split(":", r)[0]}:ref:${split(":", r)[1]}"
        ]
      }
    }
  }

  # A boundary grants nothing by itself: a role gets only what its own policies and this both allow.
  boundary_statements = [
    {
      Sid    = "Runtime"
      Effect = "Allow"
      Action = [
        "logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents", "logs:PutRetentionPolicy",
        "logs:DescribeLogGroups", "logs:DescribeLogStreams",
        "cloudwatch:PutMetricData", "xray:PutTraceSegments", "xray:PutTelemetryRecords",
        "xray:GetSamplingRules", "xray:GetSamplingTargets", "xray:GetSamplingStatisticSummaries",
        "ecr:GetAuthorizationToken", "ecr:BatchCheckLayerAvailability", "ecr:GetDownloadUrlForLayer", "ecr:BatchGetImage",
        "ssmmessages:*", "rds-db:connect",
        "ec2:CreateNetworkInterface", "ec2:DescribeNetworkInterfaces", "ec2:DeleteNetworkInterface",
        "ec2:AssignPrivateIpAddresses", "ec2:UnassignPrivateIpAddresses",
      ]
      Resource = "*"
    },
    {
      Sid    = "OwnResources"
      Effect = "Allow"
      Action = ["s3:*", "sqs:*", "sns:*", "dynamodb:*", "lambda:InvokeFunction", "secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret", "ssm:GetParameter*"]
      Resource = [
        "arn:aws:s3:::${local.prefix}-*",
        "arn:aws:sqs:${local.arn}:${local.prefix}-*",
        "arn:aws:sns:${local.arn}:${local.prefix}-*",
        "arn:aws:dynamodb:${local.arn}:table/${local.prefix}-*",
        "arn:aws:lambda:${local.arn}:function:${local.prefix}-*",
        "arn:aws:secretsmanager:${local.arn}:secret:${local.prefix}-*",
        "arn:aws:ssm:${local.arn}:parameter/${local.prefix}-*",
        "arn:aws:ssm:${local.arn}:parameter/${local.prefix}/*",
      ]
    },
    {
      # RDS names its master secrets rds!db-<id>; the tag tells whose instance it is.
      Sid       = "OwnDatabaseSecrets"
      Effect    = "Allow"
      Action    = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
      Resource  = "arn:aws:secretsmanager:${local.arn}:secret:rds!*"
      Condition = { StringLike = { "aws:ResourceTag/aws:rds:primaryDBInstanceArn" = "arn:aws:rds:${local.arn}:db:${local.prefix}-*" } }
    },
    {
      Sid       = "DecryptThroughServices"
      Effect    = "Allow"
      Action    = ["kms:Decrypt", "kms:GenerateDataKey*", "kms:DescribeKey"]
      Resource  = "arn:aws:kms:${local.arn}:key/*"
      Condition = { StringLike = { "kms:ViaService" = "*.${var.region}.amazonaws.com" } }
    },
  ]

  read_statements = [
    {
      Sid    = "Read"
      Effect = "Allow"
      Action = [
        "application-autoscaling:Describe*", "application-autoscaling:ListTagsForResource",
        "cloudwatch:DescribeAlarms", "cloudwatch:ListTagsForResource",
        "ec2:Describe*", "ecs:Describe*", "ecs:List*", "elasticloadbalancing:Describe*",
        "ecr:DescribeRepositories", "ecr:GetLifecyclePolicy", "ecr:GetRepositoryPolicy", "ecr:ListTagsForResource",
        "iam:GetRole", "iam:GetRolePolicy", "iam:GetPolicy", "iam:GetPolicyVersion", "iam:ListRolePolicies",
        "iam:ListAttachedRolePolicies", "iam:ListInstanceProfilesForRole", "iam:ListPolicyVersions",
        "kms:DescribeKey", "kms:ListAliases",
        "logs:DescribeLogGroups", "logs:ListTagsForResource",
        "rds:Describe*", "rds:ListTagsForResource",
      ]
      Resource = "*"
    },
    {
      Sid    = "ReadOwn"
      Effect = "Allow"
      Action = [
        "lambda:Get*", "lambda:List*", "s3:ListBucket", "s3:GetBucket*", "s3:GetEncryptionConfiguration",
        "s3:GetLifecycleConfiguration", "s3:GetAccelerateConfiguration", "s3:GetReplicationConfiguration",
      ]
      Resource = ["arn:aws:lambda:${local.arn}:function:${local.prefix}-*", "arn:aws:s3:::${local.prefix}-*"]
    },
    {
      Sid       = "FindState"
      Effect    = "Allow"
      Action    = "s3:ListBucket"
      Resource  = local.state_arn
      Condition = { StringLike = { "s3:prefix" = "${local.state_key}*" } }
    },
    {
      Sid      = "ReadState"
      Effect   = "Allow"
      Action   = "s3:GetObject"
      Resource = "${local.state_arn}/${local.state_key}"
    },
    {
      Sid      = "LockState"
      Effect   = "Allow"
      Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
      Resource = "${local.state_arn}/${local.state_key}.tflock"
    },
  ]

  write_statements = [
    {
      Sid      = "WriteState"
      Effect   = "Allow"
      Action   = "s3:PutObject"
      Resource = "${local.state_arn}/${local.state_key}"
    },
    {
      Sid    = "WriteOwn"
      Effect = "Allow"
      Action = ["ecs:*", "ecr:*", "s3:*", "logs:*", "rds:*", "lambda:*", "cloudwatch:*"]
      Resource = [
        "arn:aws:ecs:${local.arn}:service/${var.ecs_cluster_name}/${local.prefix}-*",
        "arn:aws:ecs:${local.arn}:task-definition/${local.prefix}-*",
        "arn:aws:ecr:${local.arn}:repository/${local.prefix}-*",
        "arn:aws:s3:::${local.prefix}-*",
        "arn:aws:logs:${local.arn}:log-group:/aws/*/${local.prefix}-*",
        "arn:aws:logs:${local.arn}:log-group:/${local.prefix}-*",
        "arn:aws:rds:${local.arn}:db:${local.prefix}-*",
        "arn:aws:rds:${local.arn}:pg:${local.prefix}-*",
        "arn:aws:rds:${local.arn}:og:${local.prefix}-*",
        "arn:aws:rds:${local.arn}:snapshot:*${local.prefix}-*",
        "arn:aws:lambda:${local.arn}:function:${local.prefix}-*",
        "arn:aws:cloudwatch:${local.arn}:alarm:${local.prefix}-*",
      ]
    },
    {
      # No resource-level permissions, or only on IDs that are unknown beforehand.
      Sid    = "WriteUnscoped"
      Effect = "Allow"
      Action = [
        "ecs:RegisterTaskDefinition", "ecs:DeregisterTaskDefinition",
        "application-autoscaling:RegisterScalableTarget", "application-autoscaling:DeregisterScalableTarget",
        "application-autoscaling:PutScalingPolicy", "application-autoscaling:DeleteScalingPolicy",
        "application-autoscaling:TagResource", "application-autoscaling:UntagResource",
      ]
      Resource = "*"
    },
    {
      Sid      = "DatabaseSubnets"
      Effect   = "Allow"
      Action   = ["rds:CreateDBInstance", "rds:ModifyDBInstance"]
      Resource = "arn:aws:rds:${local.arn}:subgrp:*"
    },
    {
      Sid      = "DatabaseMasterSecret"
      Effect   = "Allow"
      Action   = ["secretsmanager:CreateSecret", "secretsmanager:TagResource", "secretsmanager:RotateSecret"]
      Resource = "arn:aws:secretsmanager:${local.arn}:secret:rds!*"
    },
    {
      Sid      = "TargetGroups"
      Effect   = "Allow"
      Action   = ["elasticloadbalancing:*TargetGroup", "elasticloadbalancing:ModifyTargetGroupAttributes", "elasticloadbalancing:AddTags", "elasticloadbalancing:RemoveTags"]
      Resource = "arn:aws:elasticloadbalancing:${local.arn}:targetgroup/${local.target_group_prefix}*"
    },
    {
      Sid       = "CreateRules"
      Effect    = "Allow"
      Action    = "elasticloadbalancing:CreateRule"
      Resource  = "arn:aws:elasticloadbalancing:${local.arn}:listener/app/${var.alb_name}/*"
      Condition = { StringEquals = { "aws:RequestTag/Project" = var.project } }
    },
    {
      # Tags decide who owns a rule, so they can only be set on creation.
      Sid       = "TagNewRules"
      Effect    = "Allow"
      Action    = "elasticloadbalancing:AddTags"
      Resource  = "arn:aws:elasticloadbalancing:${local.arn}:listener-rule/app/${var.alb_name}/*"
      Condition = { StringEquals = { "elasticloadbalancing:CreateAction" = "CreateRule" } }
    },
    {
      Sid       = "OwnRules"
      Effect    = "Allow"
      Action    = ["elasticloadbalancing:ModifyRule", "elasticloadbalancing:DeleteRule", "elasticloadbalancing:SetRulePriorities", "elasticloadbalancing:AddTags", "elasticloadbalancing:RemoveTags"]
      Resource  = "arn:aws:elasticloadbalancing:${local.arn}:listener-rule/app/${var.alb_name}/*"
      Condition = local.own_tag
    },
    {
      Sid      = "CreateSecurityGroupsInVpc"
      Effect   = "Allow"
      Action   = "ec2:CreateSecurityGroup"
      Resource = "arn:aws:ec2:${local.arn}:vpc/*"
    },
    {
      Sid       = "CreateSecurityGroups"
      Effect    = "Allow"
      Action    = "ec2:CreateSecurityGroup"
      Resource  = "arn:aws:ec2:${local.arn}:security-group/*"
      Condition = { StringEquals = { "aws:RequestTag/Project" = var.project } }
    },
    {
      Sid       = "TagNewSecurityGroups"
      Effect    = "Allow"
      Action    = "ec2:CreateTags"
      Resource  = ["arn:aws:ec2:${local.arn}:security-group/*", "arn:aws:ec2:${local.arn}:security-group-rule/*"]
      Condition = { StringEquals = { "ec2:CreateAction" = ["CreateSecurityGroup", "AuthorizeSecurityGroupIngress", "AuthorizeSecurityGroupEgress"] } }
    },
    {
      Sid    = "OwnSecurityGroups"
      Effect = "Allow"
      Action = [
        "ec2:AuthorizeSecurityGroup*", "ec2:RevokeSecurityGroup*", "ec2:ModifySecurityGroupRules",
        "ec2:UpdateSecurityGroupRuleDescriptions*", "ec2:DeleteSecurityGroup", "ec2:CreateTags", "ec2:DeleteTags",
      ]
      Resource  = ["arn:aws:ec2:${local.arn}:security-group/*", "arn:aws:ec2:${local.arn}:security-group-rule/*"]
      Condition = local.own_tag
    },
    {
      # The rule does not exist yet, so it has no tag to check; the group above does.
      Sid      = "NewSecurityGroupRules"
      Effect   = "Allow"
      Action   = "ec2:AuthorizeSecurityGroup*"
      Resource = "arn:aws:ec2:${local.arn}:security-group-rule/*"
    },
    {
      Sid       = "RolesWithBoundary"
      Effect    = "Allow"
      Action    = ["iam:CreateRole", "iam:PutRolePermissionsBoundary", "iam:PutRolePolicy", "iam:DeleteRolePolicy", "iam:AttachRolePolicy", "iam:DetachRolePolicy"]
      Resource  = local.own_role
      Condition = { StringEquals = { "iam:PermissionsBoundary" = local.boundary_arn } }
    },
    {
      Sid      = "OwnRoles"
      Effect   = "Allow"
      Action   = ["iam:DeleteRole", "iam:UpdateRole", "iam:UpdateAssumeRolePolicy", "iam:TagRole", "iam:UntagRole"]
      Resource = local.own_role
    },
    {
      Sid      = "OwnPolicies"
      Effect   = "Allow"
      Action   = ["iam:CreatePolicy", "iam:DeletePolicy", "iam:CreatePolicyVersion", "iam:DeletePolicyVersion", "iam:TagPolicy", "iam:UntagPolicy"]
      Resource = "arn:aws:iam::${var.account_id}:policy/${local.prefix}-*"
    },
    {
      Sid       = "PassOwnRoles"
      Effect    = "Allow"
      Action    = "iam:PassRole"
      Resource  = local.own_role
      Condition = { StringEquals = { "iam:PassedToService" = ["ecs-tasks.amazonaws.com", "lambda.amazonaws.com", "monitoring.rds.amazonaws.com"] } }
    },
    {
      Sid       = "ServiceLinkedRoles"
      Effect    = "Allow"
      Action    = "iam:CreateServiceLinkedRole"
      Resource  = "arn:aws:iam::${var.account_id}:role/aws-service-role/*"
      Condition = { StringEquals = { "iam:AWSServiceName" = ["ecs.amazonaws.com", "ecs.application-autoscaling.amazonaws.com", "rds.amazonaws.com"] } }
    },
    {
      Sid      = "NeverLiftTheLimits"
      Effect   = "Deny"
      Action   = "iam:DeleteRolePermissionsBoundary"
      Resource = "*"
    },
  ]

  # RDS, ECR and the log groups of the application use the key of the infra stack.
  kms_statements = [
    {
      Sid      = "UseKey"
      Effect   = "Allow"
      Action   = ["kms:Decrypt", "kms:GenerateDataKey*"]
      Resource = var.kms_key_arn
    },
    {
      Sid       = "GrantKeyToServices"
      Effect    = "Allow"
      Action    = "kms:CreateGrant"
      Resource  = var.kms_key_arn
      Condition = { Bool = { "kms:GrantIsForAWSResource" = "true" } }
    },
  ]

  push_statements = [
    {
      Sid      = "Login"
      Effect   = "Allow"
      Action   = "ecr:GetAuthorizationToken"
      Resource = "*"
    },
    {
      Sid    = "Push"
      Effect = "Allow"
      Action = [
        "ecr:BatchCheckLayerAvailability", "ecr:BatchGetImage", "ecr:CompleteLayerUpload", "ecr:DescribeImages",
        "ecr:GetDownloadUrlForLayer", "ecr:InitiateLayerUpload", "ecr:PutImage", "ecr:UploadLayerPart",
      ]
      Resource = "arn:aws:ecr:${local.arn}:repository/${local.prefix}-*"
    },
  ]

  role_statements = {
    plan   = local.read_statements
    deploy = concat(local.read_statements, local.write_statements, local.kms_statements)
    push   = local.push_statements
  }
}
