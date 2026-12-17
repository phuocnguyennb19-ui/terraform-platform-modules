variable "name" {
  description = "IAM role name."
  type        = string

  validation {
    condition     = length(var.name) <= 64
    error_message = "IAM role names are limited to 64 characters."
  }
}

variable "description" {
  description = "Role description."
  type        = string
  default     = null
}

variable "path" {
  description = "IAM path."
  type        = string
}

variable "trusted_services" {
  description = "AWS service principals allowed to assume the role, e.g. [\"ecs-tasks.amazonaws.com\"]."
  type        = list(string)
  default     = []
}

variable "trusted_role_arns" {
  description = "IAM principals (roles/accounts) allowed to assume the role."
  type        = list(string)
  default     = []
}

variable "trust_policy_permissions" {
  description = "Extra trust policy statements (terraform-aws-modules/iam iam-role shape) for anything the shortcuts above do not cover."
  type        = any
  default     = {}
}

variable "github_oidc_subjects" {
  description = "GitHub Actions OIDC subjects (e.g. repo:org/repo:ref:refs/heads/main). Non-empty enables GitHub OIDC trust. Wildcards are rejected."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for s in var.github_oidc_subjects : !strcontains(s, "*")])
    error_message = "github_oidc_subjects must be exact subjects; wildcards let any branch or fork assume the role."
  }
}

variable "managed_policy_arns" {
  description = "Managed policies to attach (map of name => ARN)."
  type        = map(string)
  default     = {}
}

variable "inline_policy_json" {
  description = "Inline policy document (JSON, e.g. from aws_iam_policy_document). Null skips the inline policy."
  type        = string
  default     = null
}

variable "permissions_boundary" {
  description = "Permissions boundary policy ARN."
  type        = string
  default     = null
}

variable "max_session_duration" {
  description = "Maximum session duration in seconds (3600-43200)."
  type        = number
}

variable "create_instance_profile" {
  description = "Also create an EC2 instance profile."
  type        = bool
}

variable "tags" {
  description = "Tags applied to the role."
  type        = map(string)
  default     = {}
}
