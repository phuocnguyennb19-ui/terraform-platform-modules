################################################################################
# WAF: web ACL of the ALB
################################################################################

variable "waf" {
  description = "Web ACL of the ALB. name: null gives <prefix>-waf. common_rules_action: count logs what the common rules would block, block enforces them."
  type = object({
    enabled             = bool
    name                = optional(string)
    rate_limit_per_5min = number
    common_rules_action = string
  })
}

module "waf" {
  source = "../waf"
  count  = var.waf.enabled ? 1 : 0

  name                  = coalesce(var.waf.name, "${local.prefix}-waf")
  rate_limit_per_5min   = var.waf.rate_limit_per_5min
  common_rules_action   = var.waf.common_rules_action
  log_retention_in_days = var.global.log_retention_days
  kms_key_arn           = local.kms_key_arn

  tags = local.tags
}
