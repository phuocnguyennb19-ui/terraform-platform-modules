# Offline plans of infra/<env>/.
#   terraform init -backend=false && terraform test

mock_provider "aws" {
  source = "./tests/mocks"
}

run "infra_dev" {
  command = plan
  module { source = "./infra" }
  variables {
    environment = "dev"
  }
  override_data {
    target = module.infra.data.aws_caller_identity.current
    values = { account_id = "111111111111" }
  }
  assert {
    condition     = output.ecs_cluster_name == "dev-corenet-ecs"
    error_message = "The dev cluster must be named dev-corenet-ecs."
  }
}

run "infra_staging" {
  command = plan
  module { source = "./infra" }
  variables {
    environment = "staging"
  }
  override_data {
    target = module.infra.data.aws_caller_identity.current
    values = { account_id = "222222222222" }
  }
  assert {
    condition     = output.ecs_cluster_name == "stg-corenet-ecs"
    error_message = "The staging cluster must be named stg-corenet-ecs."
  }
}

run "infra_production" {
  command = plan
  module { source = "./infra" }
  variables {
    environment = "production"
  }
  override_data {
    target = module.infra.data.aws_caller_identity.current
    values = { account_id = "333333333333" }
  }
  assert {
    condition     = output.ecs_cluster_name == "prod-corenet-ecs"
    error_message = "The production cluster must be named prod-corenet-ecs."
  }
}
