output "repository_arn" {
  description = "Repository ARN."
  value       = module.this.repository_arn
}

output "repository_url" {
  description = "Repository URL for docker push/pull."
  value       = module.this.repository_url
}
