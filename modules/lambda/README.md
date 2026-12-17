# modules/lambda

Lambda function (zip hoặc container image).

Parent module: `terraform-aws-modules/lambda/aws 8.13.4`.

## Mặc định an toàn

- X-Ray tracing `Active`; log định dạng JSON, retention và mã hoá KMS.
- Biến môi trường mã hoá bằng KMS; secret không đặt trong biến môi trường mà đọc từ Secrets Manager/SSM khi chạy.
- Mặc định `arm64`; chỉ gắn VPC khi được truyền `subnet_ids`.
- Chỉ nhận đúng một nguồn code: `source_path`, `local_existing_package` hoặc `image_uri`.

## Ví dụ

```hcl
module "worker" {
  source                 = "../modules/lambda"
  name                   = "dev-myapp-worker-lambda"
  local_existing_package = "build/worker.zip"
  policy_json            = data.aws_iam_policy_document.worker.json
  kms_key_arn            = module.kms.key_arn
}
```

## Inputs

Input bắt buộc không có giá trị mặc định: stack truyền giá trị lấy từ `values.yml` của application (xem README gốc). Input "không" bắt buộc chỉ là tham chiếu tùy chọn (null/rỗng).

| Tên | Kiểu | Bắt buộc | Mô tả |
|---|---|---|---|
| `name` | `string` | **có** | Function name. |
| `description` | `string` | không | Function description. |
| `runtime` | `string` | **có** | Lambda runtime (ignored for container images). |
| `handler` | `string` | **có** | Function entry point (ignored for container images). |
| `architectures` | `list(string)` | **có** | Instruction set: [\"arm64\"] (cheaper) or [\"x86_64\"]. |
| `source_path` | `string` | không | Local source path the module packages at plan time. One of source_path, local_existing_package or image_uri is required. |
| `local_existing_package` | `string` | không | Path to a pre-built zip (built by CI). |
| `image_uri` | `string` | không | Container image URI (ECR, pinned by tag or digest). |
| `memory_size` | `number` | **có** | Memory in MB. |
| `timeout` | `number` | **có** | Timeout in seconds. |
| `reserved_concurrent_executions` | `number` | **có** | Reserved concurrency (-1 = unreserved). |
| `environment_variables` | `map(string)` | không | Non-secret environment variables. Read secrets from Secrets Manager/SSM at runtime instead. |
| `subnet_ids` | `list(string)` | không | Private subnets to attach the function to. Empty keeps it outside the VPC. |
| `security_group_ids` | `list(string)` | không | Security groups when attached to a VPC. |
| `policy_json` | `string` | không | Least-privilege IAM policy document (JSON) for the function role. Null attaches none beyond logs, tracing and VPC access. |
| `kms_key_arn` | `string` | không | KMS key for environment variables and the log group. |
| `log_retention_in_days` | `number` | **có** | Retention of the function's log group. |
| `tags` | `map(string)` | không | Tags applied to the function and its role. |

## Outputs

| Tên | Mô tả |
|---|---|
| `function_arn` | Function ARN. |
| `function_name` | Function name. |
| `role_arn` | Execution role ARN. |
