################################################################################
# CloudWatch: log groups and alarms
################################################################################

variable "cloudwatch" {
  description = "Defaults for metric alarms."
  type = object({
    alarm_actions      = list(string)
    evaluation_periods = number
  })
}

variable "log_groups" {
  description = "Shared log groups keyed by short name."
  type = map(object({
    retention_in_days = number
    log_group_class   = string
  }))
}

variable "metric_alarms" {
  description = "Metric alarms keyed by short name."
  type = map(object({
    description         = string
    namespace           = string
    metric_name         = string
    comparison_operator = string
    threshold           = number
    statistic           = string
    period              = number
    evaluation_periods  = number
    datapoints_to_alarm = number
    dimensions          = map(string)
    treat_missing_data  = string
    alarm_actions       = list(string)
    ok_actions          = list(string)
  }))
}

module "cloudwatch" {
  source = "../cloudwatch"
  count  = length(var.log_groups) + length(var.metric_alarms) > 0 ? 1 : 0

  name_prefix                = local.prefix
  kms_key_arn                = local.kms_key_arn
  default_retention_in_days  = var.global.log_retention_days
  default_evaluation_periods = var.cloudwatch.evaluation_periods
  default_alarm_actions      = var.cloudwatch.alarm_actions
  log_groups                 = var.log_groups
  metric_alarms              = var.metric_alarms

  tags = local.tags
}
