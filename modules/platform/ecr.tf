################################################################################
# ECR repositories
################################################################################

variable "ecr_repositories" {
  description = "ECR repositories keyed by short name."
  type = map(object({
    untagged_expiry_days   = number
    keep_tagged_images     = number
    read_access_arns       = list(string)
    read_write_access_arns = list(string)
  }))
}

module "ecr" {
  source   = "../ecr"
  for_each = var.ecr_repositories

  name                   = "${local.prefix}-${each.key}-ecr"
  kms_key_arn            = local.kms_key_arn
  force_delete           = var.global.force_destroy
  untagged_expiry_days   = each.value.untagged_expiry_days
  keep_tagged_images     = each.value.keep_tagged_images
  read_access_arns       = each.value.read_access_arns
  read_write_access_arns = each.value.read_write_access_arns

  tags = local.tags
}
