locals {
  account_id = data.aws_caller_identity.current.account_id
  partition  = data.aws_partition.current.partition
  region     = data.aws_region.current.region

  cloudwatch_logs_statement = {
    sid       = "AllowCloudWatchLogs"
    actions   = ["kms:Encrypt*", "kms:Decrypt*", "kms:ReEncrypt*", "kms:GenerateDataKey*", "kms:Describe*"]
    resources = ["*"]
    principals = [{
      type        = "Service"
      identifiers = ["logs.${local.region}.amazonaws.com"]
    }]
    condition = [{
      test     = "ArnLike"
      variable = "kms:EncryptionContext:aws:logs:arn"
      values   = ["arn:${local.partition}:logs:${local.region}:${local.account_id}:log-group:*"]
    }]
  }

  fargate_statements = [
    {
      sid       = "AllowFargateEphemeralStorageDataKey"
      actions   = ["kms:GenerateDataKeyWithoutPlaintext"]
      resources = ["*"]
      principals = [{
        type        = "Service"
        identifiers = ["fargate.amazonaws.com"]
      }]
      condition = [{
        test     = "StringEquals"
        variable = "kms:EncryptionContext:aws:ecs:clusterAccount"
        values   = [local.account_id]
      }]
    },
    {
      sid       = "AllowFargateEphemeralStorageGrant"
      actions   = ["kms:CreateGrant"]
      resources = ["*"]
      principals = [{
        type        = "Service"
        identifiers = ["fargate.amazonaws.com"]
      }]
      condition = [
        {
          test     = "StringEquals"
          variable = "kms:EncryptionContext:aws:ecs:clusterAccount"
          values   = [local.account_id]
        },
        {
          test     = "ForAllValues:StringEquals"
          variable = "kms:GrantOperations"
          values   = ["Decrypt"]
        },
      ]
    },
  ]

  key_statements = concat(
    var.allow_cloudwatch_logs ? [local.cloudwatch_logs_statement] : [],
    var.allow_fargate_ephemeral_storage ? local.fargate_statements : [],
    var.additional_key_statements,
  )
}
