# Network root (template): every value comes from values.yml in this directory, all logic from the
# network module. Copy this folder for another network (environment, account or region) and edit values.yml.
# Backend (backend.tf, generated) and provider must live in the root module, so they are the only config here.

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
      cloudwatch = endpoints.value
      ec2        = endpoints.value
      iam        = endpoints.value
      kms        = endpoints.value
      logs       = endpoints.value
      s3         = endpoints.value
      sts        = endpoints.value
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

module "network" {
  # In the network repository: pin a release of the module repository, e.g.
  #   source = "git::https://git.example.com/platform/terraform-aws-platform.git//modules/network?ref=v1.0.0"
  source = "../../../modules/network"

  values      = local.values
  environment = local.environment
}

output "network" {
  description = "Everything the network module exposes (IDs, CIDRs, endpoints)."
  value       = module.network

  precondition {
    condition     = jsonencode(local.backend_rendered) == jsonencode({ backend = local.values.backend, provider = local.values.provider })
    error_message = "backend.tf does not match the backend and provider sections of values.yml: run ../backend.sh, then terraform init -reconfigure (or -migrate-state)."
  }
}
