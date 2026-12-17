# Application root: values come from ../../values.yml, all logic from the platform module.
# Backend and provider must live in the root module, so they are the only config here.

terraform {
  required_version = ">= 1.5.7, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }

  # Partial configuration: bucket, region and locking come from backend.hcl at init time.
  backend "s3" {
    key     = "production/terraform.tfstate"
    encrypt = true
  }
}

locals {
  environment = "production"
  values      = yamldecode(file("${path.module}/../../values.yml"))
  identity    = merge(local.values, try(local.values.environments[local.environment], {}))
}

provider "aws" {
  region              = local.identity.region
  allowed_account_ids = [tostring(local.identity.aws_account_id)]

  default_tags {
    tags = {
      Project     = local.values.project
      Environment = local.environment
      ManagedBy   = "terraform"
    }
  }
}

module "myapp" {
  # In the application repository: pin a release of the module repository, e.g.
  #   source = "git::https://git.example.com/platform/terraform-aws-platform.git?ref=v1.0.0"
  source = "../../../.."

  values      = local.values
  environment = local.environment
}

output "myapp" {
  description = "Everything the platform module exposes (names, ARNs, endpoints)."
  value       = module.myapp
}
