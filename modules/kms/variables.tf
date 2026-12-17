variable "name" {
  description = "Key name; the alias becomes alias/<name>."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,62}$", var.name))
    error_message = "name must be lowercase alphanumeric or '-', 2-63 chars."
  }
}

variable "description" {
  description = "Key description. Defaults to a generated one."
  type        = string
  default     = null
}

variable "deletion_window_in_days" {
  description = "Waiting period before a scheduled key deletion completes (7-30)."
  type        = number
  validation {
    condition     = var.deletion_window_in_days >= 7 && var.deletion_window_in_days <= 30
    error_message = "deletion_window_in_days must be between 7 and 30."
  }
}

variable "rotation_period_in_days" {
  description = "Automatic rotation period (90-2560 days). Rotation is always enabled."
  type        = number
}

variable "key_administrators" {
  description = "IAM ARNs allowed to administer the key, in addition to the account root (default policy)."
  type        = list(string)
  default     = []
}

variable "key_users" {
  description = "IAM ARNs allowed to use the key for cryptographic operations."
  type        = list(string)
  default     = []
}

variable "allow_cloudwatch_logs" {
  description = "Allow CloudWatch Logs in this account and region to encrypt log groups with the key."
  type        = bool
}

variable "allow_fargate_ephemeral_storage" {
  description = "Allow Fargate in this account to encrypt task ephemeral storage with the key (ECS managed storage)."
  type        = bool
}

variable "additional_key_statements" {
  description = "Extra key policy statements, same shape as terraform-aws-modules/kms key_statements."
  type        = any
  default     = []
}

variable "multi_region" {
  description = "Create a multi-Region primary key."
  type        = bool
}

variable "tags" {
  description = "Tags applied to the key."
  type        = map(string)
  default     = {}
}
