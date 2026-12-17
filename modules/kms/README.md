# modules/kms

Customer managed key dùng chung cho một environment.

Parent module: `terraform-aws-modules/kms/aws 4.2.2`.

## Mặc định an toàn

- Luôn bật rotation (mặc định 365 ngày); deletion window 30 ngày.
- Default policy cấp quyền cho account root; quyền sử dụng thực tế được quản lý bằng IAM.
- Thêm statement cho CloudWatch Logs của account/region hiện tại để mã hoá log group.
- Thêm statement cho `fargate.amazonaws.com`: được tạo data key và grant `Decrypt` trong phạm vi account, để mã hoá ephemeral storage của task Fargate.

## Ví dụ

```hcl
module "kms" {
  source = "../modules/kms"
  name   = "prod-myapp-kms"
  tags   = module.common.tags
}
```

## Inputs

Input bắt buộc không có giá trị mặc định: stack truyền giá trị lấy từ `values.yml` của application (xem README gốc). Input "không" bắt buộc chỉ là tham chiếu tùy chọn (null/rỗng).

| Tên | Kiểu | Bắt buộc | Mô tả |
|---|---|---|---|
| `name` | `string` | **có** | Key name; the alias becomes alias/<name>. |
| `description` | `string` | không | Key description. Defaults to a generated one. |
| `deletion_window_in_days` | `number` | **có** | Waiting period before a scheduled key deletion completes (7-30). |
| `rotation_period_in_days` | `number` | **có** | Automatic rotation period (90-2560 days). Rotation is always enabled. |
| `key_administrators` | `list(string)` | không | IAM ARNs allowed to administer the key, in addition to the account root (default policy). |
| `key_users` | `list(string)` | không | IAM ARNs allowed to use the key for cryptographic operations. |
| `allow_cloudwatch_logs` | `bool` | **có** | Allow CloudWatch Logs in this account and region to encrypt log groups with the key. |
| `allow_fargate_ephemeral_storage` | `bool` | **có** | Allow Fargate in this account to encrypt task ephemeral storage with the key (ECS managed storage). |
| `additional_key_statements` | `any` | không | Extra key policy statements, same shape as terraform-aws-modules/kms key_statements. |
| `multi_region` | `bool` | **có** | Create a multi-Region primary key. |
| `tags` | `map(string)` | không | Tags applied to the key. |

## Outputs

| Tên | Mô tả |
|---|---|
| `key_arn` | ARN of the KMS key. |
| `key_id` | ID of the KMS key. |
| `alias_arn` | ARN of the key alias. |
