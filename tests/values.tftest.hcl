# Rendering of a values file: layers of an item, and typo detection.
#   terraform init -backend=false && terraform test

run "environment_item_keeps_shared_keys" {
  command = plan
  module { source = "./modules/values" }
  variables {
    environment = "dev"
    values = merge(yamldecode(file("examples/app-shared-cluster/value.yml")), {
      ecs_services = { api = { cpu = 1024, secrets = { DB = "arn:aws:ssm:ap-southeast-1:111111111111:parameter/db" } } }
    })
  }
  assert {
    condition     = output.collections.ecs_services.api.cpu == 1024 && length(output.collections.ecs_services.api.secrets) == 1
    error_message = "An item in environments.<env> must keep the keys of the same item at the top level."
  }
  assert {
    condition     = output.collections.ecs_services.api.alb_host_headers[0] == "shop.dev.example.com"
    error_message = "The keys of environments.<env> must win."
  }
}

run "unknown_key_in_a_section_fails" {
  command = plan
  module { source = "./modules/values" }
  variables {
    environment = "dev"
    values = merge(yamldecode(file("examples/app-shared-cluster/value.yml")), {
      infra = { enabled = true, project = "corenet", alb_listener_port = 80, alb_nam = "typo" }
    })
  }
  expect_failures = [output.sections]
}
