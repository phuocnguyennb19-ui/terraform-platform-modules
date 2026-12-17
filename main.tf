# Entry module. An application calls only this module:
#
#   module "web" {
#     source      = "git::https://git.example.com/platform/terraform-aws-platform.git?ref=v1.0.0"
#     values      = yamldecode(file("${path.module}/values.yml"))
#     environment = "dev"
#   }
#
# Everything else (rendering the values, wiring every component) happens here.

module "values" {
  source = "./modules/values"

  values      = var.values
  environment = var.environment
}

module "platform" {
  source = "./modules/platform"

  project           = module.values.identity.project
  owner             = module.values.identity.owner
  region            = module.values.identity.region
  environment       = var.environment
  environment_short = module.values.environment_short
  global            = module.values.sections.global

  infra      = module.values.sections.infra
  kms        = module.values.sections.kms
  vpc        = module.values.sections.vpc
  alb        = module.values.sections.alb
  waf        = module.values.sections.waf
  ecs        = module.values.sections.ecs
  eks        = module.values.sections.eks
  cloudwatch = module.values.sections.cloudwatch
  ci         = module.values.sections.ci

  ci_projects        = module.values.collections.ci_projects
  security_groups    = module.values.collections.security_groups
  alb_listeners      = module.values.collections.alb_listeners
  alb_target_groups  = module.values.collections.alb_target_groups
  ec2_instances      = module.values.collections.ec2_instances
  ecs_services       = module.values.collections.ecs_services
  eks_node_groups    = module.values.collections.eks_node_groups
  eks_access_entries = module.values.collections.eks_access_entries
  eks_addons         = module.values.collections.eks_addons
  rds_instances      = module.values.collections.rds_instances
  s3_buckets         = module.values.collections.s3_buckets
  ecr_repositories   = module.values.collections.ecr_repositories
  iam_roles          = module.values.collections.iam_roles
  lambda_functions   = module.values.collections.lambda_functions
  log_groups         = module.values.collections.log_groups
  metric_alarms      = module.values.collections.metric_alarms
}

# The caller's provider must point at the account and region in the values file.
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

check "provider_matches_values" {
  assert {
    condition     = data.aws_caller_identity.current.account_id == tostring(module.values.identity.aws_account_id)
    error_message = "The AWS provider runs in account ${data.aws_caller_identity.current.account_id}, but the values file says ${module.values.identity.aws_account_id}."
  }
  assert {
    condition     = data.aws_region.current.region == module.values.identity.region
    error_message = "The AWS provider runs in ${data.aws_region.current.region}, but the values file says ${module.values.identity.region}."
  }
}
