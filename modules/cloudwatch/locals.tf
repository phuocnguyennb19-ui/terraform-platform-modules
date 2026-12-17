locals {
  alarms = {
    for k, a in var.metric_alarms : k => merge(a, {
      evaluation_periods = coalesce(a.evaluation_periods, var.default_evaluation_periods)
      alarm_actions      = a.alarm_actions != null ? a.alarm_actions : var.default_alarm_actions
      ok_actions         = a.ok_actions != null ? a.ok_actions : var.default_alarm_actions
    })
  }
}
