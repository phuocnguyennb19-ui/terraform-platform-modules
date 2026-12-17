output "task_definition_arn" {
  description = "Task definition ARN including the revision."
  value       = module.this.task_definition_arn

  precondition {
    condition     = !contains(keys(var.sidecars), var.container_name) && !contains(keys(var.sidecars), local.log_router_name)
    error_message = "A sidecar may not reuse the application container name or the reserved name log-router."
  }

  precondition {
    condition = alltrue(flatten([for s in values(local.specs) : [for c in keys(s.depends_on) :
    contains(keys(local.container_definitions), c)]]))
    error_message = "depends_on and depends_on_containers may only name containers of this task."
  }
}

output "family" {
  description = "Task definition family."
  value       = module.this.task_definition_family
}

output "revision" {
  description = "Task definition revision."
  value       = module.this.task_definition_revision
}

output "container_name" {
  description = "Application container name."
  value       = var.container_name
}

output "container_port" {
  description = "Application container port."
  value       = var.container_port
}

output "task_exec_role_arn" {
  description = "Task execution role ARN (image pull, logs, secrets)."
  value       = module.this.task_exec_iam_role_arn
}

output "task_role_arn" {
  description = "Task role ARN (permissions of the application)."
  value       = module.this.tasks_iam_role_arn
}

output "firelens_log_group_name" {
  description = "Log group the FireLens router writes the containers' logs to; null without log_router."
  value       = one(aws_cloudwatch_log_group.firelens[*].name)
}
