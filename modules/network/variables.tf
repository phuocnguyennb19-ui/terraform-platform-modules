variable "values" {
  description = "The environment's values.yml, decoded (yamldecode). Holds every value; see examples/infra/network/<env>/values.yml."
  type        = any
}

variable "environment" {
  description = "Environment of the values file: dev, staging or production (Environment tag)."
  type        = string

  validation {
    condition     = contains(["dev", "staging", "production"], var.environment)
    error_message = "environment must be one of: dev, staging, production."
  }
}
