# Offline plans of the modules network and ecs-app.
#   terraform init -backend=false && terraform test

mock_provider "aws" {
  source = "./tests/mocks"
}

run "network_module" {
  command = plan
  module { source = "./modules/network" }

  variables {
    values      = merge(yamldecode(file("examples/infra/network/values.yml")), { aws_account_id = "111111111111" })
    environment = "production"
  }

  assert {
    condition     = output.name_prefix == "prod-corenet"
    error_message = "Names must start with <env>-<project>."
  }
}

run "ecs_app_module" {
  command = plan
  module { source = "./modules/ecs-app" }

  variables {
    values = merge(yamldecode(file("examples/infra/ecs/values.yml")), { aws_account_id = "111111111111" })
    network = {
      vpc_id             = "vpc-00000000000000000"
      vpc_cidr_block     = "10.10.0.0/16"
      public_subnet_ids  = ["subnet-00000000000000001", "subnet-00000000000000002"]
      private_subnet_ids = ["subnet-00000000000000003", "subnet-00000000000000004"]
      security_group_ids = { app = "sg-00000000000000000", web = "sg-00000000000000001" }
    }
  }

  assert {
    condition     = output.cluster.name == "prod-corenet-apps-ecs"
    error_message = "The cluster must be named <env>-<project>-<cluster>-ecs."
  }
}
