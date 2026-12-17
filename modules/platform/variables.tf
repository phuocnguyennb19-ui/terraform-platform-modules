################################################################################
# Every value comes from the application's values.yml, rendered by modules/values.
# Types here are strict and carry no defaults: a missing
# or mistyped key fails at plan instead of silently falling back.
# This file: what every component uses. The variables of a service are in its own file, <service>.tf.
################################################################################

variable "project" {
  description = "Project name; second segment of every resource name."
  type        = string
}

variable "environment" {
  description = "dev, staging or production."
  type        = string
}

variable "environment_short" {
  description = "Short environment code, first segment of every resource name (naming.environment_short)."
  type        = string
}

variable "region" {
  description = "AWS region of the stack."
  type        = string
}

variable "owner" {
  description = "Owner tag."
  type        = string
}

variable "global" {
  description = "Cross-cutting settings: governance tags, permissions boundary, log retention, deletion protection, force destroy."
  type = object({
    cost_center              = string
    data_classification      = string
    repository               = string
    tags                     = map(string)
    permissions_boundary_arn = string
    log_retention_days       = number
    deletion_protection      = bool
    force_destroy            = bool
  })
}
