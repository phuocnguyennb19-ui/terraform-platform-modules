################################################################################
# S3 buckets
################################################################################

variable "s3_buckets" {
  description = "S3 buckets keyed by short name. expiration_days: delete every object after that many days; null keeps them."
  type = map(object({
    versioning                             = bool
    use_kms                                = bool
    noncurrent_version_expiration_days     = number
    abort_incomplete_multipart_upload_days = number
    attach_lb_log_delivery_policy          = bool
    object_lock_enabled                    = bool
    expiration_days                        = optional(number)
  }))
}

module "s3" {
  source   = "../s3"
  for_each = var.s3_buckets

  # Globally unique: <env>-<project>-<key>-<region>-<account_id>-s3
  bucket_name                            = "${local.prefix}-${each.key}-${local.context.region_short}-${local.account_id}-s3"
  kms_key_arn                            = each.value.use_kms ? local.kms_key_arn : null
  versioning                             = each.value.versioning
  force_destroy                          = var.global.force_destroy
  noncurrent_version_expiration_days     = each.value.noncurrent_version_expiration_days
  abort_incomplete_multipart_upload_days = each.value.abort_incomplete_multipart_upload_days
  attach_lb_log_delivery_policy          = each.value.attach_lb_log_delivery_policy
  object_lock_enabled                    = each.value.object_lock_enabled
  lifecycle_rules = each.value.expiration_days == null ? [] : [{
    id         = "expire-objects"
    enabled    = true
    filter     = {}
    expiration = { days = each.value.expiration_days }
  }]

  tags = local.tags
}
