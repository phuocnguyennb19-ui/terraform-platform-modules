locals {
  # Keep the object itself known at plan time: the parent module counts on rule != null,
  # and a KMS ARN created in the same apply is unknown until then.
  sse_rule = {
    bucket_key_enabled = var.kms_key_arn != null
    apply_server_side_encryption_by_default = {
      sse_algorithm     = var.kms_key_arn == null ? "AES256" : "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
  }

  default_lifecycle_rules = [
    {
      id                                     = "abort-incomplete-multipart"
      enabled                                = true
      abort_incomplete_multipart_upload_days = var.abort_incomplete_multipart_upload_days
      filter                                 = {}
    },
    {
      id      = "expire-noncurrent-versions"
      enabled = var.versioning
      filter  = {}
      noncurrent_version_expiration = {
        noncurrent_days = var.noncurrent_version_expiration_days
      }
    },
  ]
}
