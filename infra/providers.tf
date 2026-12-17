provider "aws" {
  region              = local.values.region
  allowed_account_ids = [tostring(local.values.aws_account_id)]

  default_tags {
    tags = {
      Project     = local.values.project
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}
