################################################################################
# Lambda functions
################################################################################

variable "lambda_functions" {
  description = "Lambda functions keyed by short name."
  type = map(object({
    description                    = string
    runtime                        = string
    handler                        = string
    architectures                  = list(string)
    source_path                    = string
    local_existing_package         = string
    image_uri                      = string
    memory_size                    = number
    timeout                        = number
    reserved_concurrent_executions = number
    environment_variables          = map(string)
    in_vpc                         = bool
    security_group_keys            = list(string)
    policy_json                    = string
  }))
}

module "lambda" {
  source   = "../lambda"
  for_each = var.lambda_functions

  name                           = "${local.prefix}-${each.key}-lambda"
  description                    = each.value.description
  runtime                        = each.value.runtime
  handler                        = each.value.handler
  architectures                  = each.value.architectures
  source_path                    = each.value.source_path
  local_existing_package         = each.value.local_existing_package
  image_uri                      = each.value.image_uri
  memory_size                    = each.value.memory_size
  timeout                        = each.value.timeout
  reserved_concurrent_executions = each.value.reserved_concurrent_executions
  environment_variables          = each.value.environment_variables
  subnet_ids                     = each.value.in_vpc ? local.private_subnet_ids : []
  security_group_ids             = [for k in each.value.security_group_keys : local.security_group_ids[k]]
  policy_json                    = each.value.policy_json
  permissions_boundary           = var.global.permissions_boundary_arn
  kms_key_arn                    = local.kms_key_arn
  log_retention_in_days          = var.global.log_retention_days

  tags = local.tags
}
