# Naming, tags and account: what every component uses. One file per AWS service next to this one;
# shared_infra.tf looks up the cluster, VPC and ALB of an infra stack.

data "aws_caller_identity" "current" {}

module "common" {
  source = "../common"

  project             = var.project
  environment         = var.environment
  environment_short   = var.environment_short
  region              = var.region
  owner               = var.owner
  cost_center         = var.global.cost_center
  repository          = var.global.repository
  data_classification = var.global.data_classification
  tags                = var.global.tags
}

locals {
  context = module.common.context

  # Names: <env>-<project>[-<key>]-<aws service>, e.g. dev-shop-api-ecs.
  prefix     = local.context.name_prefix
  tags       = local.context.tags
  account_id = data.aws_caller_identity.current.account_id
}
