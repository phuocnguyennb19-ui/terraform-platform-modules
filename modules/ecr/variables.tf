variable "name" {
  description = "Repository name, e.g. <project>/<service>."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]+(?:[._-][a-z0-9]+)*(?:/[a-z0-9]+(?:[._-][a-z0-9]+)*)*$", var.name))
    error_message = "name must be a valid ECR repository name (lowercase, '/', '.', '_', '-')."
  }
}

variable "kms_key_arn" {
  description = "KMS key for image encryption. Null uses AES256."
  type        = string
  default     = null
}

variable "force_delete" {
  description = "Delete the repository even if it contains images. Keep false outside dev."
  type        = bool
}

variable "untagged_expiry_days" {
  description = "Expire untagged images after this many days."
  type        = number
}

variable "keep_tagged_images" {
  description = "Number of most recent tagged images to keep."
  type        = number
}

variable "read_access_arns" {
  description = "IAM principal ARNs allowed to pull images."
  type        = list(string)
  default     = []
}

variable "read_write_access_arns" {
  description = "IAM principal ARNs allowed to push and pull images (CI roles)."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Tags applied to the repository."
  type        = map(string)
  default     = {}
}
