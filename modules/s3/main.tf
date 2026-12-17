module "this" {
  source  = "terraform-aws-modules/s3-bucket/aws"
  version = "5.18.0"

  bucket        = var.bucket_name
  force_destroy = var.force_destroy

  # Block every form of public access and disable ACLs.
  block_public_acls        = true
  block_public_policy      = true
  ignore_public_acls       = true
  restrict_public_buckets  = true
  control_object_ownership = true
  object_ownership         = "BucketOwnerEnforced"

  versioning = {
    enabled = var.versioning
  }

  server_side_encryption_configuration = {
    rule = local.sse_rule
  }

  attach_deny_insecure_transport_policy = true
  attach_require_latest_tls_policy      = true
  attach_lb_log_delivery_policy         = var.attach_lb_log_delivery_policy
  attach_policy                         = var.policy != null
  policy                                = var.policy

  lifecycle_rule = concat(local.default_lifecycle_rules, var.lifecycle_rules)

  logging = var.logging_target_bucket == null ? null : {
    target_bucket = var.logging_target_bucket
    target_prefix = "${var.bucket_name}/"
  }

  object_lock_enabled = var.object_lock_enabled

  tags = var.tags
}
