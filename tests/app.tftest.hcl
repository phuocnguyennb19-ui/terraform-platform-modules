# Offline plans of an application on the shared clusters of infra/.
#   terraform init -backend=false && terraform test

mock_provider "aws" {
  source = "./tests/mocks"
}

# The mock has one account ID for all environments.
override_data {
  target = data.aws_caller_identity.current
  values = { account_id = "111111111111" }
}

variables {
  values = yamldecode(file("examples/app-shared-cluster/value.yml"))
}

run "app_dev" {
  command = plan
  variables {
    environment = "dev"
  }
  assert {
    condition     = output.ecs_cluster_name == "dev-corenet-ecs"
    error_message = "The dev application must run in dev-corenet-ecs."
  }
  assert {
    condition     = output.vpc == null && output.alb == null
    error_message = "An application on the shared infra must not create a VPC or an ALB."
  }
}

run "app_staging" {
  command = plan
  variables {
    environment = "staging"
  }
  assert {
    condition     = output.ecs_cluster_name == "stg-corenet-ecs"
    error_message = "The staging application must run in stg-corenet-ecs."
  }
  expect_failures = [check.provider_matches_values]
}

run "app_production" {
  command = plan
  variables {
    environment = "production"
  }
  assert {
    condition     = output.ecs_cluster_name == "prod-corenet-ecs"
    error_message = "The production application must run in prod-corenet-ecs."
  }
  expect_failures = [check.provider_matches_values]
}
