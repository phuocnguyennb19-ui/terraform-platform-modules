module "this" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role"
  version = "6.12.0"

  name            = var.name
  use_name_prefix = false
  description     = var.description
  path            = var.path

  trust_policy_permissions = local.trust_policy_permissions

  enable_github_oidc = length(var.github_oidc_subjects) > 0
  oidc_subjects      = var.github_oidc_subjects

  policies                       = var.managed_policy_arns
  create_inline_policy           = var.inline_policy_json != null
  source_inline_policy_documents = var.inline_policy_json == null ? [] : [var.inline_policy_json]

  permissions_boundary    = var.permissions_boundary
  max_session_duration    = var.max_session_duration
  create_instance_profile = var.create_instance_profile

  tags = var.tags
}
