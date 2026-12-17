data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}
data "aws_region" "current" {}

module "this" {
  source  = "terraform-aws-modules/kms/aws"
  version = "4.2.2"

  description             = coalesce(var.description, "Customer managed key ${var.name}")
  aliases                 = [var.name]
  deletion_window_in_days = var.deletion_window_in_days
  enable_key_rotation     = true
  rotation_period_in_days = var.rotation_period_in_days
  multi_region            = var.multi_region

  # Default policy grants the account root full access; IAM policies then govern use.
  enable_default_policy = true
  key_administrators    = var.key_administrators
  key_users             = var.key_users
  key_statements        = local.key_statements

  tags = var.tags
}
