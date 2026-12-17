################################################################################
# KMS: the customer managed key every component uses
################################################################################

variable "kms" {
  description = "Shared customer managed key used by every component. name: alias/<name>, null gives <prefix>-kms."
  type = object({
    enabled                         = bool
    name                            = optional(string)
    deletion_window_in_days         = number
    rotation_period_in_days         = number
    multi_region                    = bool
    key_administrators              = list(string)
    allow_cloudwatch_logs           = bool
    allow_fargate_ephemeral_storage = bool
  })
}

locals {
  # Cross-component wiring. Null/empty when the producing component is disabled.
  kms_key_arn = one(concat(module.kms[*].key_arn, data.aws_kms_alias.infra[*].target_key_arn))
  # Known at plan time, unlike the ARN of a key created in the same apply.
  kms_enabled = var.kms.enabled || local.use_shared_kms
}

module "kms" {
  source = "../kms"
  count  = var.kms.enabled ? 1 : 0

  name                            = coalesce(var.kms.name, "${local.prefix}-kms")
  deletion_window_in_days         = var.kms.deletion_window_in_days
  rotation_period_in_days         = var.kms.rotation_period_in_days
  multi_region                    = var.kms.multi_region
  key_administrators              = var.kms.key_administrators
  allow_cloudwatch_logs           = var.kms.allow_cloudwatch_logs
  allow_fargate_ephemeral_storage = var.kms.allow_fargate_ephemeral_storage

  tags = local.tags
}
