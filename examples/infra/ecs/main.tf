# ECS root (template): one Fargate service with three containers (nginx -> nodejs, fluent-bit as
# log router) behind an ALB, in the VPC of ../network. Every value comes from values.yml in this
# directory, all logic from modules/ecs-app; the network is read from the network root's state.
terraform {
  # 1.11: first release with S3 native state locking (backend use_lockfile) as GA.
  required_version = ">= 1.11.0, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }
  # The S3 backend block lives in backend.tf, rendered from the backend section of values.yml
  # by ../backend.sh (a backend block cannot read files itself).
}

locals {
  values      = yamldecode(file("${path.module}/values.yml"))
  environment = local.values.environment

  provider_values = local.values.provider
  connection = {
    endpoint                 = local.provider_values.endpoint
    profile                  = local.provider_values.profile
    shared_config_files      = local.provider_values.shared_config_files == null ? null : [for f in local.provider_values.shared_config_files : pathexpand(f)]
    shared_credentials_files = local.provider_values.shared_credentials_files == null ? null : [for f in local.provider_values.shared_credentials_files : pathexpand(f)]
    custom_ca_bundle         = local.provider_values.custom_ca_bundle == null ? null : pathexpand(local.provider_values.custom_ca_bundle)
  }

  # Same connection as the S3 backend of this root (backend.sh adds it there); nulls are dropped.
  emulator = local.connection.endpoint != null
  state_connection = {
    bucket                   = local.values.network.state_bucket
    key                      = local.values.network.state_key
    region                   = local.values.backend.region
    profile                  = local.connection.profile
    shared_config_files      = local.connection.shared_config_files
    shared_credentials_files = local.connection.shared_credentials_files
    custom_ca_bundle         = local.connection.custom_ca_bundle
    endpoints                = local.emulator ? { s3 = local.connection.endpoint, sts = local.connection.endpoint, iam = local.connection.endpoint } : null
    use_path_style           = local.emulator ? true : null
  }
}

provider "aws" {
  region              = local.values.region
  allowed_account_ids = [tostring(local.values.aws_account_id)]

  # Connection from values.yml: real AWS when endpoint is null, otherwise the local emulator.
  profile                  = local.connection.profile
  shared_config_files      = local.connection.shared_config_files
  shared_credentials_files = local.connection.shared_credentials_files
  custom_ca_bundle         = local.connection.custom_ca_bundle
  s3_use_path_style        = local.connection.endpoint != null

  dynamic "endpoints" {
    for_each = local.connection.endpoint == null ? [] : [local.connection.endpoint]
    content {
      appautoscaling = endpoints.value
      cloudwatch     = endpoints.value
      ec2            = endpoints.value
      ecr            = endpoints.value
      ecs            = endpoints.value
      elbv2          = endpoints.value
      iam            = endpoints.value
      kms            = endpoints.value
      logs           = endpoints.value
      s3             = endpoints.value
      sts            = endpoints.value
    }
  }

  default_tags {
    tags = {
      Project     = local.values.project
      Environment = local.environment
      ManagedBy   = "terraform"
    }
  }
}

# The VPC platform: outputs of examples/infra/network (read-only access to its state).
data "terraform_remote_state" "network" {
  backend = "s3"
  config  = { for k, v in local.state_connection : k => v if v != null }
}

module "ecs_app" {
  # Production: pin the module by git ref instead of a relative path, e.g.
  #   source = "git::https://git.example.com/platform/terraform-aws-platform.git//modules/ecs-app?ref=v1.0.0"
  source = "../../../modules/ecs-app"

  values = local.values
  network = {
    vpc_id             = data.terraform_remote_state.network.outputs.network.vpc_id
    vpc_cidr_block     = data.terraform_remote_state.network.outputs.network.vpc_cidr_block
    public_subnet_ids  = data.terraform_remote_state.network.outputs.network.subnets.public.ids
    private_subnet_ids = data.terraform_remote_state.network.outputs.network.subnets.private.ids
    security_group_ids = data.terraform_remote_state.network.outputs.network.security_group_ids
  }
}

output "ecs_app" {
  value = module.ecs_app

  precondition {
    condition     = jsonencode(local.backend_rendered) == jsonencode({ backend = local.values.backend, provider = local.values.provider })
    error_message = "backend.tf does not match the backend and provider sections of values.yml: run ../backend.sh, then terraform init -reconfigure (or -migrate-state)."
  }
}
