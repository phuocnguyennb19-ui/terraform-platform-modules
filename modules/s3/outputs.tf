output "bucket_id" {
  description = "Bucket name."
  value       = module.this.s3_bucket_id

  # Including its policy: the ALB tests the bucket when access logs are switched on.
  depends_on = [module.this]
}

output "bucket_arn" {
  description = "Bucket ARN."
  value       = module.this.s3_bucket_arn
}

output "bucket_regional_domain_name" {
  description = "Regional domain name of the bucket."
  value       = module.this.s3_bucket_bucket_regional_domain_name
}
