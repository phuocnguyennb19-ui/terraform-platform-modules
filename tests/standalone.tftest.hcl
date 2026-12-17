# Offline plans of stacks without an infra section: they keep their own VPC, ALB and cluster.
#   terraform init -backend=false && terraform test

mock_provider "aws" {
  source = "./tests/mocks"
}

# The mock has one account ID for all environments.
override_data {
  target = data.aws_caller_identity.current
  values = { account_id = "111111111111" }
}

run "standalone_dev" {
  command = plan
  variables {
    values      = yamldecode(file("examples/values.full.yml"))
    environment = "dev"
  }
  assert {
    condition     = output.ecs_cluster_name == "dev-myapp-ecs" && output.vpc != null
    error_message = "A standalone stack must create its own cluster and VPC."
  }
}

run "standalone_nginx" {
  command = plan
  variables {
    values      = yamldecode(file("examples/nginx-ecs/values.yml"))
    environment = "dev"
  }
  assert {
    condition     = output.ecs_cluster_name == "dev-nginxdemo-ecs" && output.alb != null
    error_message = "A standalone stack must create its own cluster and ALB."
  }
}
