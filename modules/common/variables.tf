variable "project" {
  description = "Project or product name. Lowercase letters, digits and hyphens; used as the first segment of every resource name."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,18}[a-z0-9]$", var.project))
    error_message = "project must be 3-20 chars, lowercase alphanumeric or '-', starting with a letter."
  }
}

variable "environment" {
  description = "Deployment environment: dev, staging or production (Environment tag)."
  type        = string

  validation {
    condition     = contains(["dev", "staging", "production"], var.environment)
    error_message = "environment must be one of: dev, staging, production."
  }
}

variable "region" {
  description = "AWS region, e.g. ap-southeast-1. Used for the short region code in globally unique names."
  type        = string

  validation {
    condition     = can(regex("^[a-z]{2}(-gov)?-[a-z]+-[0-9]$", var.region))
    error_message = "region must look like an AWS region code, e.g. ap-southeast-1."
  }
}

variable "owner" {
  description = "Team or person accountable for the resources (Owner tag)."
  type        = string
}

variable "environment_short" {
  description = "Short environment code used in names, e.g. dev, stg, prod."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]{2,4}$", var.environment_short))
    error_message = "environment_short must be 2-4 lowercase alphanumeric characters."
  }
}

variable "cost_center" {
  description = "Cost allocation code (CostCenter tag)."
  type        = string
}

variable "repository" {
  description = "Source repository that manages these resources (Repository tag). Null omits the tag."
  type        = string
  default     = null
}

variable "data_classification" {
  description = "Data classification tag: public, internal, confidential or restricted."
  type        = string

  validation {
    condition     = contains(["public", "internal", "confidential", "restricted"], var.data_classification)
    error_message = "data_classification must be one of: public, internal, confidential, restricted."
  }
}

variable "tags" {
  description = "Additional tags merged over the standard tags. Standard tag keys cannot be overridden here."
  type        = map(string)
  default     = {}
}
