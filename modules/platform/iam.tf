################################################################################
# IAM roles
################################################################################

variable "iam_roles" {
  description = "IAM roles keyed by short name."
  type = map(object({
    description             = string
    path                    = string
    max_session_duration    = number
    trusted_services        = list(string)
    trusted_role_arns       = list(string)
    github_oidc_subjects    = list(string)
    managed_policy_arns     = map(string)
    inline_policy_json      = string
    create_instance_profile = bool
  }))
}

locals {
  admin_policies = distinct([
    for arn in concat(
      flatten([for r in values(var.iam_roles) : values(r.managed_policy_arns)]),
      flatten([for s in values(var.ecs_services) : values(s.task_role_policy_arns)]),
      flatten([for i in values(var.ec2_instances) : values(i.iam_role_policies)]),
    ) : arn if anytrue([for n in ["AdministratorAccess", "PowerUserAccess", "IAMFullAccess"] : endswith(arn, ":policy/${n}")])
  ])
}

module "iam" {
  source   = "../iam"
  for_each = var.iam_roles

  name                    = "${local.prefix}-${each.key}-role"
  description             = each.value.description
  path                    = each.value.path
  max_session_duration    = each.value.max_session_duration
  trusted_services        = each.value.trusted_services
  trusted_role_arns       = each.value.trusted_role_arns
  github_oidc_subjects    = each.value.github_oidc_subjects
  managed_policy_arns     = each.value.managed_policy_arns
  inline_policy_json      = each.value.inline_policy_json
  permissions_boundary    = var.global.permissions_boundary_arn
  create_instance_profile = each.value.create_instance_profile

  tags = local.tags
}
