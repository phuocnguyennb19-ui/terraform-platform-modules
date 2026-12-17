output "arns" {
  description = "plan, deploy and push: AWS_ROLE_ARN of the CI environments terraform-plan/<env>, terraform/<env> and ecr/<env>. boundary: global.permissions_boundary_arn of the application."
  value = merge(
    { for k, r in aws_iam_role.this : k => r.arn },
    { boundary = aws_iam_policy.boundary.arn },
  )
}

output "policy_sizes" {
  description = "Characters of each policy. IAM allows 10240 for the inline policies of a role and 6144 for the boundary."
  value = merge(
    { for k, p in aws_iam_role_policy.this : k => length(p.policy) },
    { boundary = length(aws_iam_policy.boundary.policy) },
  )
}
