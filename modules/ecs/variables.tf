variable "name" {
  description = "ECS cluster name."
  type        = string
}

variable "container_insights" {
  description = "Container Insights mode: enabled, enhanced or disabled."
  type        = string
  validation {
    condition     = contains(["enabled", "enhanced", "disabled"], var.container_insights)
    error_message = "container_insights must be enabled, enhanced or disabled."
  }
}

variable "fargate_weight" {
  description = "Weight of FARGATE in the default capacity provider strategy."
  type        = number
}

variable "fargate_spot_weight" {
  description = "Weight of FARGATE_SPOT in the default capacity provider strategy (0 disables Spot)."
  type        = number
}

variable "fargate_base" {
  description = "Tasks always placed on FARGATE (on-demand) before weights apply."
  type        = number
}

variable "log_retention_in_days" {
  description = "Retention of the cluster's execute-command log group."
  type        = number
}

variable "kms_key_arn" {
  description = "KMS key for ECS Exec sessions, the log group and Fargate ephemeral storage."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags applied to the cluster."
  type        = map(string)
  default     = {}
}
