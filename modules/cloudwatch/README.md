# modules/cloudwatch

Log group và metric alarm dùng chung.

Parent module: `terraform-aws-modules/cloudwatch/aws 6.0.0 (log-group, metric-alarm)`.

## Mặc định an toàn

- Log group `/<name_prefix>/<key>`, mã hoá KMS, retention lấy từ `global.log_retention_days` khi log group không đặt riêng.
- Alarm gửi về `default_alarm_actions` (SNS) khi không khai báo riêng; cũng gửi thông báo khi trở về OK.

## Ví dụ

```hcl
module "observability" {
  source                = "../modules/cloudwatch"
  name_prefix           = "prod-myapp"
  kms_key_arn           = module.kms.key_arn
  default_alarm_actions = ["arn:aws:sns:ap-southeast-1:333333333333:oncall"]
  log_groups            = { app = {} }
  metric_alarms = {
    alb-5xx = {
      description         = "ALB 5xx > 10/5m"
      namespace           = "AWS/ApplicationELB"
      metric_name         = "HTTPCode_ELB_5XX_Count"
      statistic           = "Sum"
      comparison_operator = "GreaterThanThreshold"
      threshold           = 10
      dimensions          = { LoadBalancer = "app/prod-myapp-alb/123" }
    }
  }
}
```

## Inputs

Input bắt buộc không có giá trị mặc định: stack truyền giá trị lấy từ `values.yml` của application (xem README gốc). Input "không" bắt buộc chỉ là tham chiếu tùy chọn (null/rỗng).

| Tên | Kiểu | Bắt buộc | Mô tả |
|---|---|---|---|
| `name_prefix` | `string` | **có** | Prefix for log group and alarm names: log groups become /<name_prefix>/<key>, alarms <name_prefix>-<key>. |
| `kms_key_arn` | `string` | không | KMS key for log group encryption. |
| `default_retention_in_days` | `number` | **có** | Retention applied to log groups that do not set their own. |
| `log_groups` | `map(object` | không | Log groups to create, keyed by short name. |
| `default_alarm_actions` | `list(string)` | không | SNS topic ARNs notified by alarms that do not set their own actions. |
| `default_evaluation_periods` | `number` | **có** | Evaluation periods for alarms that do not set their own. |
| `metric_alarms` | `map(object` | không | Metric alarms, keyed by short name. |
| `tags` | `map(string)` | không | Tags applied to log groups and alarms. |

## Outputs

| Tên | Mô tả |
|---|---|
| `log_group_names` | Log group names by key. |
| `log_group_arns` | Log group ARNs by key. |
| `metric_alarm_arns` | Alarm ARNs by key. |
