module "this" {
  source  = "terraform-aws-modules/ecr/aws"
  version = "3.2.1"

  repository_name                 = var.name
  repository_type                 = "private"
  repository_image_tag_mutability = "IMMUTABLE"
  repository_image_scan_on_push   = true
  repository_encryption_type      = var.kms_key_arn == null ? "AES256" : "KMS"
  repository_kms_key              = var.kms_key_arn
  repository_force_delete         = var.force_delete

  create_repository_policy          = local.has_access_policy
  attach_repository_policy          = local.has_access_policy
  repository_read_access_arns       = var.read_access_arns
  repository_read_write_access_arns = var.read_write_access_arns

  create_lifecycle_policy     = true
  repository_lifecycle_policy = local.lifecycle_policy

  tags = var.tags
}
