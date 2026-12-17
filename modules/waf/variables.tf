variable "name" {
  description = "Name of the web ACL."
  type        = string
}

variable "rate_limit_per_5min" {
  description = "Requests one IP may send in 5 minutes before it is blocked."
  type        = number

  validation {
    condition     = var.rate_limit_per_5min >= 10
    error_message = "rate_limit_per_5min must be at least 10."
  }
}

variable "common_rules_action" {
  description = "AWSManagedRulesCommonRuleSet: count (only log) or block."
  type        = string

  validation {
    condition     = contains(["count", "block"], var.common_rules_action)
    error_message = "common_rules_action must be count or block."
  }
}

variable "log_retention_in_days" {
  description = "Retention of the WAF log group."
  type        = number
}

variable "kms_key_arn" {
  description = "KMS key of the log group."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags applied to the web ACL and the log group."
  type        = map(string)
  default     = {}
}
