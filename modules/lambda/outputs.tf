output "function_arn" {
  description = "Function ARN."
  value       = module.this.lambda_function_arn

  precondition {
    condition     = length(compact([var.source_path, var.local_existing_package, var.image_uri])) == 1
    error_message = "Lambda ${var.name}: set exactly one of source_path, local_existing_package or image_uri."
  }
}

output "function_name" {
  description = "Function name."
  value       = module.this.lambda_function_name
}

output "role_arn" {
  description = "Execution role ARN."
  value       = module.this.lambda_role_arn
}
