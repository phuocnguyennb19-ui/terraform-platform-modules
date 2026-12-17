variable "values" {
  description = "The application's values.yml, decoded (yamldecode). Holds every value; see examples/*/values.yml."
  type        = any
}

variable "environment" {
  description = "Environment to render from the values file: dev, staging or production (selects environments.<env>)."
  type        = string
}
