output "instance_id" {
  description = "EC2 instance ID."
  value       = module.this.id
}

output "private_ip" {
  description = "Private IPv4 address."
  value       = module.this.private_ip
}

output "iam_role_arn" {
  description = "ARN of the instance role."
  value       = module.this.iam_role_arn
}
