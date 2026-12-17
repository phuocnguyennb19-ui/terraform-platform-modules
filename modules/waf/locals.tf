locals {
  managed_rule_groups = {
    AWSManagedRulesAmazonIpReputationList = { priority = 10, action = "block" }
    AWSManagedRulesKnownBadInputsRuleSet  = { priority = 20, action = "block" }
    # The group with the most false positives (body size, for example), hence its own switch.
    AWSManagedRulesCommonRuleSet = { priority = 30, action = var.common_rules_action }
  }
}
