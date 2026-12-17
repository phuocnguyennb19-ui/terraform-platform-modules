# Application with its own VPC, ALB and cluster, for every environment. Values come from
# ../values.full.yml (in an application repository: values.yml next to this file), all logic from the
# platform module. Backend and provider must live in the root module, so they are the only config here.
#
#   terraform init -reconfigure -backend-config=backend.hcl -backend-config="key=<environment>/terraform.tfstate"
#   terraform plan -var="environment=<environment>" -out=tfplan

terraform {
  required_version = ">= 1.5.7, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }

  # Partial configuration: bucket, region and locking come from backend.hcl, key from the command line.
  backend "s3" {
    encrypt = true
  }
}

variable "environment" {
  description = "Environment to deploy: a key of environments in the values file. One state per environment."
  type        = string
}

locals {
  values   = yamldecode(file("${path.module}/../values.full.yml"))
  identity = merge(local.values, try(local.values.environments[var.environment], {}))
}

provider "aws" {
  region              = local.identity.region
  allowed_account_ids = [tostring(local.identity.aws_account_id)]

  default_tags {
    tags = {
      Project     = local.values.project
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}

module "myapp" {
  # In the application repository: pin a release of the module repository, e.g.
  #   source = "git::https://git.example.com/platform/terraform-aws-platform.git?ref=v1.0.0"
  source = "../.."

  values      = local.values
  environment = var.environment
}

output "myapp" {
  description = "Everything the platform module exposes (names, ARNs, endpoints)."
  value       = module.myapp
}
