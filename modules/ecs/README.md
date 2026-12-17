# modules/ecs

ECS cluster chạy Fargate / Fargate Spot. Service và task definition nằm ở hai child module riêng:
[`ecs-task-definition`](../ecs-task-definition) và [`ecs-service`](../ecs-service).

Parent module: `terraform-aws-modules/ecs/aws 7.8.0` (chỉ dùng phần cluster, `services = {}`).

## Mặc định an toàn

- Bật Container Insights (`enabled`/`enhanced`).
- ECS Exec: log ghi vào CloudWatch (mã hoá), phiên mã hoá bằng KMS.
- Ephemeral storage của Fargate mã hoá bằng KMS. Key policy cần statement cho `fargate.amazonaws.com`; module `kms` có sẵn statement này.
- Capacity provider strategy mặc định của cluster: `fargate_base` task chạy on-demand, phần còn lại chia theo trọng số FARGATE/FARGATE_SPOT. Service không đặt `launch_type`, nên dùng strategy này.

## Ví dụ

```hcl
module "ecs" {
  source              = "../modules/ecs"
  name                = "prod-myapp-ecs"
  container_insights  = "enhanced"
  fargate_spot_weight = 0
  kms_key_arn         = module.kms.key_arn
}
```

## Inputs

Input bắt buộc không có giá trị mặc định: stack truyền giá trị lấy từ `values.yml` của application (xem README gốc). Input "không" bắt buộc chỉ là tham chiếu tùy chọn (null/rỗng).

| Tên | Kiểu | Bắt buộc | Mô tả |
|---|---|---|---|
| `name` | `string` | **có** | ECS cluster name. |
| `container_insights` | `string` | **có** | Container Insights mode: enabled, enhanced or disabled. |
| `fargate_weight` | `number` | **có** | Weight of FARGATE in the default capacity provider strategy. |
| `fargate_spot_weight` | `number` | **có** | Weight of FARGATE_SPOT in the default capacity provider strategy (0 disables Spot). |
| `fargate_base` | `number` | **có** | Tasks always placed on FARGATE (on-demand) before weights apply. |
| `log_retention_in_days` | `number` | **có** | Retention of the cluster's execute-command log group. |
| `kms_key_arn` | `string` | không | KMS key for ECS Exec sessions, the log group and Fargate ephemeral storage. |
| `tags` | `map(string)` | không | Tags applied to the cluster. |

## Outputs

| Tên | Mô tả |
|---|---|
| `cluster_arn` | ECS cluster ARN. |
| `cluster_name` | ECS cluster name. |
