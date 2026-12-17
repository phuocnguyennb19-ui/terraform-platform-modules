output "log_group_names" {
  description = "Log group names by key."
  value       = { for k, m in module.log_group : k => m.cloudwatch_log_group_name }
}

output "log_group_arns" {
  description = "Log group ARNs by key."
  value       = { for k, m in module.log_group : k => m.cloudwatch_log_group_arn }
}

output "metric_alarm_arns" {
  description = "Alarm ARNs by key."
  value       = { for k, m in module.metric_alarm : k => m.cloudwatch_metric_alarm_arn }
}
