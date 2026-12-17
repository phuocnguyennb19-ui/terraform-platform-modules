# modules/waf

Web ACL (regional) cho một ALB. Viết trực tiếp bằng resource AWS, không có parent module.

| Thứ tự | Rule | Hành động |
|---|---|---|
| 0 | Số request của một IP trong 5 phút vượt `rate_limit_per_5min` | block |
| 10 | `AWSManagedRulesAmazonIpReputationList` | block |
| 20 | `AWSManagedRulesKnownBadInputsRuleSet` | block |
| 30 | `AWSManagedRulesCommonRuleSet` | theo `common_rules_action`: `count` hoặc `block` |

Chỉ request bị chặn hoặc bị đếm được ghi vào log group `aws-waf-logs-<name>`; header `authorization` và `cookie` bị che.

Module chỉ tạo web ACL. ALB gắn nó qua `web_acl_arn` và `associate_web_acl` của `modules/alb`; `modules/platform` làm việc này
khi `waf.enabled: true`. Input: xem `variables.tf`.
