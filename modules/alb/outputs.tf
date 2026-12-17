output "arn" {
  description = "Load balancer ARN."
  value       = module.this.arn

  precondition {
    condition     = var.internal || var.certificate_arn != null
    error_message = "An internet-facing ALB (internal = false) requires certificate_arn; plain HTTP is only allowed for internal load balancers."
  }
}

output "dns_name" {
  description = "Load balancer DNS name."
  value       = module.this.dns_name
}

output "zone_id" {
  description = "Hosted zone ID of the load balancer (Route 53 alias records)."
  value       = module.this.zone_id
}

output "security_group_id" {
  description = "Security group attached to the load balancer."
  value       = module.this.security_group_id
}

output "listeners" {
  description = "Created listeners."
  value       = module.this.listeners
}

output "target_groups" {
  description = "Created target groups."
  value       = module.this.target_groups
}
