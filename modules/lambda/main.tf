module "this" {
  source  = "terraform-aws-modules/lambda/aws"
  version = "8.13.4"

  function_name = var.name
  description   = var.description
  architectures = var.architectures
  memory_size   = var.memory_size
  timeout       = var.timeout

  package_type           = local.is_image ? "Image" : "Zip"
  image_uri              = var.image_uri
  runtime                = local.is_image ? null : var.runtime
  handler                = local.is_image ? null : var.handler
  create_package         = local.create_package
  source_path            = var.source_path
  local_existing_package = var.local_existing_package

  reserved_concurrent_executions = var.reserved_concurrent_executions
  environment_variables          = var.environment_variables
  kms_key_arn                    = var.kms_key_arn

  role_permissions_boundary = var.permissions_boundary

  tracing_mode          = "Active"
  attach_tracing_policy = true

  vpc_subnet_ids         = local.in_vpc ? var.subnet_ids : null
  vpc_security_group_ids = local.in_vpc ? var.security_group_ids : null
  attach_network_policy  = local.in_vpc

  attach_policy_json = var.policy_json != null
  policy_json        = var.policy_json

  cloudwatch_logs_retention_in_days = var.log_retention_in_days
  cloudwatch_logs_kms_key_id        = var.kms_key_arn
  logging_log_format                = "JSON"

  tags = var.tags
}
