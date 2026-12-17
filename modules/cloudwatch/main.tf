module "log_group" {
  source   = "terraform-aws-modules/cloudwatch/aws//modules/log-group"
  version  = "6.0.0"
  for_each = var.log_groups

  name              = "/${var.name_prefix}-${each.key}-log"
  retention_in_days = coalesce(each.value.retention_in_days, var.default_retention_in_days)
  kms_key_id        = var.kms_key_arn
  log_group_class   = each.value.log_group_class

  tags = var.tags
}

module "metric_alarm" {
  source   = "terraform-aws-modules/cloudwatch/aws//modules/metric-alarm"
  version  = "6.0.0"
  for_each = local.alarms

  alarm_name          = "${var.name_prefix}-${each.key}-alarm"
  alarm_description   = each.value.description
  namespace           = each.value.namespace
  metric_name         = each.value.metric_name
  comparison_operator = each.value.comparison_operator
  threshold           = each.value.threshold
  statistic           = each.value.statistic
  period              = each.value.period
  evaluation_periods  = each.value.evaluation_periods
  datapoints_to_alarm = each.value.datapoints_to_alarm
  dimensions          = each.value.dimensions
  treat_missing_data  = each.value.treat_missing_data
  alarm_actions       = each.value.alarm_actions
  ok_actions          = each.value.ok_actions

  tags = var.tags
}
