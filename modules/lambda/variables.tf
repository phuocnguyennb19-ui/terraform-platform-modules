variable "name" {
  description = "Function name."
  type        = string

  validation {
    condition     = length(var.name) <= 64
    error_message = "Lambda function names are limited to 64 characters."
  }
}

variable "description" {
  description = "Function description."
  type        = string
  default     = null
}

variable "runtime" {
  description = "Lambda runtime (ignored for container images)."
  type        = string
}

variable "handler" {
  description = "Function entry point (ignored for container images)."
  type        = string
}

variable "architectures" {
  description = "Instruction set: [\"arm64\"] (cheaper) or [\"x86_64\"]."
  type        = list(string)
}

variable "source_path" {
  description = "Local source path the module packages at plan time. One of source_path, local_existing_package or image_uri is required."
  type        = string
  default     = null
}

variable "local_existing_package" {
  description = "Path to a pre-built zip (built by CI)."
  type        = string
  default     = null
}

variable "image_uri" {
  description = "Container image URI (ECR, pinned by tag or digest)."
  type        = string
  default     = null
}

variable "memory_size" {
  description = "Memory in MB."
  type        = number
}

variable "timeout" {
  description = "Timeout in seconds."
  type        = number
}

variable "reserved_concurrent_executions" {
  description = "Reserved concurrency (-1 = unreserved)."
  type        = number
}

variable "environment_variables" {
  description = "Non-secret environment variables. Read secrets from Secrets Manager/SSM at runtime instead."
  type        = map(string)
  default     = {}
}

variable "subnet_ids" {
  description = "Private subnets to attach the function to. Empty keeps it outside the VPC."
  type        = list(string)
  default     = []
}

variable "security_group_ids" {
  description = "Security groups when attached to a VPC."
  type        = list(string)
  default     = []
}

variable "policy_json" {
  description = "Least-privilege IAM policy document (JSON) for the function role. Null attaches none beyond logs, tracing and VPC access."
  type        = string
  default     = null
}

variable "kms_key_arn" {
  description = "KMS key for environment variables and the log group."
  type        = string
  default     = null
}

variable "log_retention_in_days" {
  description = "Retention of the function's log group."
  type        = number
}

variable "permissions_boundary" {
  description = "Permissions boundary of the function role. Null sets none."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags applied to the function and its role."
  type        = map(string)
  default     = {}
}
