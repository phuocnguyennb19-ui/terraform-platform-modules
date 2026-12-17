variable "name_prefix" {
  description = "Prefix for log group and alarm names: log groups become /<name_prefix>-<key>-log, alarms <name_prefix>-<key>-alarm."
  type        = string
}

variable "kms_key_arn" {
  description = "KMS key for log group encryption."
  type        = string
  default     = null
}

variable "default_retention_in_days" {
  description = "Retention applied to log groups that do not set their own."
  type        = number
}

variable "log_groups" {
  description = "Log groups to create, keyed by short name."
  type = map(object({
    retention_in_days = optional(number)
    log_group_class   = optional(string)
  }))
  default = {}
}

variable "default_alarm_actions" {
  description = "SNS topic ARNs notified by alarms that do not set their own actions."
  type        = list(string)
  default     = []
}

variable "default_evaluation_periods" {
  description = "Evaluation periods for alarms that do not set their own."
  type        = number
}

variable "metric_alarms" {
  description = "Metric alarms, keyed by short name."
  type = map(object({
    description         = string
    namespace           = string
    metric_name         = string
    comparison_operator = string
    threshold           = number
    statistic           = optional(string)
    period              = optional(number)
    evaluation_periods  = optional(number)
    datapoints_to_alarm = optional(number)
    dimensions          = optional(map(string))
    treat_missing_data  = optional(string)
    alarm_actions       = optional(list(string))
    ok_actions          = optional(list(string))
  }))
  default = {}
}

variable "tags" {
  description = "Tags applied to log groups and alarms."
  type        = map(string)
  default     = {}
}
