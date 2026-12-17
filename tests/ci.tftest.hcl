# CI access of one application: who may assume the roles, and what they can never do.
#   terraform init -backend=false && terraform test

mock_provider "aws" {
  source = "./tests/mocks"
}

run "ci_project" {
  command = plan
  module { source = "./modules/ci-project" }

  variables {
    project             = "shop"
    environment         = "production"
    environment_short   = "prod"
    region              = "ap-southeast-1"
    account_id          = "333333333333"
    oidc_provider_arn   = "arn:aws:iam::333333333333:oidc-provider/gitlab.example.com"
    oidc_provider_host  = "gitlab.example.com"
    gitlab_project_path = "shop/api"
    gitlab_project_id   = 42
    refs                = ["tag:v*"]
    state_bucket        = "corenet-prod-tfstate"
    ecs_cluster_name    = "prod-corenet-ecs"
    alb_name            = "prod-corenet-alb"
    kms_key_arn         = "arn:aws:kms:ap-southeast-1:333333333333:key/00000000-0000-0000-0000-000000000000"
  }

  assert {
    condition = alltrue([
      for r in aws_iam_role.this :
      jsondecode(r.assume_role_policy).Statement[0].Condition.StringLike["gitlab.example.com:sub"] == ["project_path:shop/api:ref_type:tag:ref:v*"]
    ])
    error_message = "Only the refs of the application's own GitLab project may assume its roles."
  }

  assert {
    condition = alltrue([
      for s in jsondecode(aws_iam_role_policy.this["deploy"].policy).Statement :
      s.Condition.StringEquals["iam:PermissionsBoundary"] == "arn:aws:iam::333333333333:policy/ci/prod-shop-boundary-policy"
      if s.Effect == "Allow" && contains(flatten([s.Action]), "iam:CreateRole")
    ])
    error_message = "The deploy role may create roles only with the boundary."
  }

  assert {
    condition = alltrue([
      for s in jsondecode(aws_iam_policy.boundary.policy).Statement :
      length([for a in flatten([s.Action]) : a if a == "*" || startswith(a, "iam:") || startswith(a, "sts:")]) == 0
    ])
    error_message = "The boundary must not allow everything, IAM or assuming other roles."
  }

  assert {
    condition     = output.policy_sizes.deploy <= 10240 && output.policy_sizes.plan <= 10240 && output.policy_sizes.boundary <= 6144
    error_message = "A policy is over the IAM size limit."
  }
}
