# Checks every template in ../ and ../../values.full.yml against its module's schema, offline: the render modules create no
# resources and need no provider, so `terraform plan` here only evaluates the schema checks.
# A schema change that the template does not follow (or the reverse) fails this plan.
#   cd examples/template/check && terraform init -backend=false && terraform plan

terraform {
  required_version = ">= 1.5.7, < 2.0.0"
}

locals {
  network  = yamldecode(file("${path.module}/../network.values.yml"))
  ecs_app  = yamldecode(file("${path.module}/../ecs-app.values.yml"))
  platform = yamldecode(file("${path.module}/../../values.full.yml"))
}

module "network" {
  source = "../../../modules/network-values"

  values = local.network
}

module "ecs_app" {
  source = "../../../modules/ecs-app-values"

  values = local.ecs_app
}

module "platform" {
  source   = "../../../modules/values"
  for_each = toset(keys(local.platform.environments))

  values      = local.platform
  environment = each.key
}

output "checked" {
  description = "Templates that passed their schema checks."
  value = {
    network  = module.network.identity
    ecs_app  = module.ecs_app.identity
    platform = { for env, m in module.platform : env => m.identity }
  }
}
