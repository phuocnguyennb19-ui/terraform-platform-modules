################################################################################
# CI access: GitLab OIDC provider, and per application its CI roles and permissions boundary.
# They belong to the infra stack: an application must not be able to change its own limits.
################################################################################

variable "ci" {
  description = "GitLab CI access. gitlab_url: https URL of the GitLab instance, which AWS must reach. state_bucket: S3 bucket with the Terraform state of the applications."
  type = object({
    enabled      = bool
    gitlab_url   = string
    state_bucket = string
  })
}

variable "ci_projects" {
  description = "Applications that deploy to this environment, keyed by their project. refs: branch:<name> or tag:<name>, * allowed."
  type = map(object({
    gitlab_project_path = string
    gitlab_project_id   = number
    refs                = list(string)
  }))

  validation {
    condition = alltrue(flatten([
      for a in keys(var.ci_projects) : [for b in keys(var.ci_projects) : a == b || !startswith(b, "${a}-")]
    ]))
    error_message = "ci_projects: one project name is the start of another (shop and shop-admin). Access goes by name prefix, so the first could change the resources of the second."
  }

  validation {
    condition     = alltrue(flatten([for p in values(var.ci_projects) : [for r in p.refs : can(regex("^(branch|tag):[A-Za-z0-9]", r))]]))
    error_message = "ci_projects refs must be branch:<name> or tag:<name>, and must not start with a wildcard."
  }
}

resource "aws_iam_openid_connect_provider" "gitlab" {
  count = var.ci.enabled ? 1 : 0

  url            = var.ci.gitlab_url
  client_id_list = ["sts.amazonaws.com"]

  tags = merge(local.tags, { Name = "${local.prefix}-gitlab-oidc" })
}

module "ci_project" {
  source   = "../ci-project"
  for_each = var.ci.enabled ? var.ci_projects : {}

  project           = each.key
  environment       = var.environment
  environment_short = var.environment_short
  region            = var.region
  account_id        = local.account_id

  oidc_provider_arn   = aws_iam_openid_connect_provider.gitlab[0].arn
  oidc_provider_host  = trimsuffix(trimprefix(var.ci.gitlab_url, "https://"), "/")
  gitlab_project_path = each.value.gitlab_project_path
  gitlab_project_id   = each.value.gitlab_project_id
  refs                = each.value.refs
  state_bucket        = var.ci.state_bucket

  ecs_cluster_name = coalesce(var.ecs.name, "${local.prefix}-ecs")
  alb_name         = coalesce(var.alb.name, "${local.prefix}-alb")
  kms_key_arn      = local.kms_key_arn

  tags = local.tags
}
