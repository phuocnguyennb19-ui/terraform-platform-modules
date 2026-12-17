variable "bucket_name" {
  description = "Globally unique bucket name (built by the caller from the naming convention)."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", var.bucket_name))
    error_message = "bucket_name must be 3-63 chars of lowercase letters, digits, '.' or '-'."
  }
}

variable "kms_key_arn" {
  description = "KMS key for SSE-KMS. Null falls back to SSE-S3 (required for ALB access-log buckets)."
  type        = string
  default     = null
}

variable "versioning" {
  description = "Enable object versioning."
  type        = bool
}

variable "force_destroy" {
  description = "Allow destroying a non-empty bucket. Keep false outside dev."
  type        = bool
}

variable "noncurrent_version_expiration_days" {
  description = "Delete noncurrent object versions after this many days."
  type        = number
}

variable "abort_incomplete_multipart_upload_days" {
  description = "Abort incomplete multipart uploads after this many days."
  type        = number
}

variable "lifecycle_rules" {
  description = "Extra lifecycle rules (terraform-aws-modules/s3-bucket shape), appended to the defaults."
  type        = any
  default     = []
}

variable "logging_target_bucket" {
  description = "Bucket receiving server access logs. Null disables access logging."
  type        = string
  default     = null
}

variable "attach_lb_log_delivery_policy" {
  description = "Allow ELB access-log delivery (use with kms_key_arn = null)."
  type        = bool
}

variable "policy" {
  description = "Extra bucket policy JSON, merged with the TLS-only statements."
  type        = string
  default     = null
}

variable "object_lock_enabled" {
  description = "Enable S3 Object Lock (WORM). Cannot be disabled later."
  type        = bool
}

variable "tags" {
  description = "Tags applied to the bucket."
  type        = map(string)
  default     = {}
}
