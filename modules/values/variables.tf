variable "values" {
  description = "Decoded application values file (values.yml): shared sections, collections and item_defaults at the top level, per-environment overrides under environments.<env>."
  type        = any
}

variable "environment" {
  description = "Environment to render: dev, staging or production. Selects environments.<env> in the values file."
  type        = string

  validation {
    condition     = contains(["dev", "staging", "production"], var.environment)
    error_message = "environment must be one of: dev, staging, production."
  }
}
