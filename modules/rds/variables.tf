variable "name" {
  description = "DB instance identifier."
  type        = string
}

variable "engine" {
  description = "Database engine: postgres or mysql."
  type        = string
  validation {
    condition     = contains(["postgres", "mysql"], var.engine)
    error_message = "engine must be postgres or mysql."
  }
}

variable "engine_version" {
  description = "Engine version (major or major.minor). Minor upgrades are applied automatically in the maintenance window."
  type        = string
}

variable "major_engine_version" {
  description = "Major version used for the parameter/option group family. Null derives it from engine_version."
  type        = string
  default     = null
}

variable "instance_class" {
  description = "DB instance class."
  type        = string
}

variable "allocated_storage" {
  description = "Initial storage in GiB."
  type        = number
}

variable "max_allocated_storage" {
  description = "Storage autoscaling ceiling in GiB (0 disables autoscaling)."
  type        = number
}

variable "db_name" {
  description = "Initial database name."
  type        = string
}

variable "username" {
  description = "Master username. The password is generated and stored in Secrets Manager by RDS."
  type        = string
}

variable "db_subnet_group_name" {
  description = "Existing DB subnet group (database subnets of the VPC module)."
  type        = string
}

variable "security_group_ids" {
  description = "Security groups attached to the instance."
  type        = list(string)
}

variable "multi_az" {
  description = "Deploy a standby in another AZ."
  type        = bool
}

variable "backup_retention_period" {
  description = "Days of automated backups (1-35)."
  type        = number
  validation {
    condition     = var.backup_retention_period >= 1 && var.backup_retention_period <= 35
    error_message = "backup_retention_period must be between 1 and 35; 0 would disable backups."
  }
}

variable "deletion_protection" {
  description = "Protect the instance from deletion."
  type        = bool
}

variable "skip_final_snapshot" {
  description = "Skip the final snapshot on deletion."
  type        = bool
}

variable "performance_insights_enabled" {
  description = "Enable Performance Insights."
  type        = bool
}

variable "monitoring_interval" {
  description = "Enhanced Monitoring interval in seconds (0 disables)."
  type        = number
}

variable "log_retention_in_days" {
  description = "Retention of the exported database log groups."
  type        = number
}

variable "kms_key_arn" {
  description = "KMS key for storage, Performance Insights, the master secret and logs. Null uses AWS managed keys."
  type        = string
  default     = null
}

variable "parameters" {
  description = "Extra DB parameters (list of {name, value, apply_method}), appended to the secure defaults."
  type        = list(map(string))
  default     = []
}

variable "ca_cert_identifier" {
  description = "Server certificate authority, e.g. rds-ca-rsa2048-g1."
  type        = string
}

variable "backup_window" {
  description = "Daily automated backup window (UTC), e.g. 03:00-04:00."
  type        = string
}

variable "maintenance_window" {
  description = "Weekly maintenance window (UTC), e.g. Sun:04:30-Sun:05:30."
  type        = string
}

variable "performance_insights_retention_period" {
  description = "Performance Insights retention in days (7 or a multiple of 31)."
  type        = number
}

variable "permissions_boundary" {
  description = "Permissions boundary of the Enhanced Monitoring role. Null sets none."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags applied to the instance and its groups."
  type        = map(string)
  default     = {}
}
