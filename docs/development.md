# Phát triển module

## Thêm một module mới

1. Tạo `modules/<service>/` với các file `main.tf`, `variables.tf`, `outputs.tf`, `locals.tf`, `versions.tf` và `README.md`.
   Gọi parent module với version pin chính xác. Không đặt `default` cho giá trị cấu hình; chỉ cố định guardrail bảo mật.
2. Đăng ký section kèm đủ danh sách khóa (`required_sections` / `optional_sections`), hoặc collection và template, trong
   `modules/values/locals.tf`. Khóa không đăng ký sẽ bị từ chối.
3. Thêm khóa mới vào `examples/values.full.yml` và ghi trong release note: mọi application phải thêm khóa đó
   vào `values.yml` khi nâng `ref`, vì module không có giá trị mặc định.
4. Tạo `modules/platform/<service>.tf` chứa biến (kiểu chặt, không default), locals và lời gọi module của service, với tên
   `"${local.prefix}-..."` và `tags = local.tags`. Thêm output tương ứng.
5. Truyền `module.values.sections.<x>` hoặc `module.values.collections.<x>` vào `module "platform"` trong `main.tf` của entry module, rồi chạy
   `terraform fmt` và `terraform validate` ở cả 3 environment.
6. Thêm khóa vào template tương ứng trong `examples/template/` (module mới có schema riêng: thêm file mẫu và một
   `module` trong `examples/template/check/main.tf`).

## Quản lý version

| Thành phần | Ràng buộc |
|---|---|
| Terraform | Module: `>= 1.5.7, < 2.0.0`; `infra/`: `>= 1.10.0` (`use_lockfile`); CI: 1.17.3 |
| Provider AWS: application / entry + platform / child | `~> 6.75` / `>= 6.71, < 7.0` / mức tối thiểu mà parent module yêu cầu |
| Lock file | `.terraform.lock.hcl` cạnh `main.tf` của application: commit file này. Repo module không có lock file |
| Repo module | Application pin bằng `?ref=<tag>`; nâng version = đổi `ref`, rồi `terraform init -upgrade` và review plan |

| Child module | Parent module | Version |
|---|---|---|
| vpc | terraform-aws-modules/vpc/aws | 6.9.0 |
| eks | terraform-aws-modules/eks/aws | 21.30.2 |
| ecs (cluster) | terraform-aws-modules/ecs/aws | 7.8.0 |
| ecs-task-definition | terraform-aws-modules/ecs/aws//modules/service (`create_service = false`) | 7.8.0 |
| ecs-service | terraform-aws-modules/ecs/aws//modules/service (`create_task_definition = false`) | 7.8.0 |
| alb | terraform-aws-modules/alb/aws | 10.5.1 |
| rds | terraform-aws-modules/rds/aws | 6.13.1 (xem ghi chú) |
| s3 | terraform-aws-modules/s3-bucket/aws | 5.18.0 |
| security-group | terraform-aws-modules/security-group/aws | 6.0.0 |
| ec2 | terraform-aws-modules/ec2-instance/aws | 6.4.1 |
| ecr | terraform-aws-modules/ecr/aws | 3.2.1 |
| iam | terraform-aws-modules/iam/aws//modules/iam-role | 6.12.0 |
| lambda | terraform-aws-modules/lambda/aws | 8.13.4 |
| cloudwatch | terraform-aws-modules/cloudwatch/aws//modules/{log-group,metric-alarm} | 6.0.0 |
| kms | terraform-aws-modules/kms/aws | 4.2.2 |

Ghi chú: `rds` 7.x yêu cầu Terraform >= 1.11.1, nên đang pin bản 6.13.1 để chạy được với Terraform 1.5.7 trên máy hiện tại.
Khi nâng Terraform lên 1.11 trở lên, có thể nâng `rds` lên 7.x. Đọc UPGRADE guide của module trước khi nâng.

Quy trình nâng version: sửa `version` trong `modules/<service>/main.tf`, đọc CHANGELOG/UPGRADE của parent module,
chạy `terraform init -upgrade` rồi `plan` lần lượt dev → staging → production. Mọi `replace`/`destroy` trong plan phải
được review trước khi apply.

## Test

```bash
terraform init -backend=false
terraform test                                  # plan giả lập, không cần AWS
terraform test -filter=tests/infra.tftest.hcl   # chỉ một nhóm
```

`tests/infra` (3 environment của `infra/`), `tests/app` (app trên cluster chung), `tests/standalone` (stack tự có VPC),
`tests/modules` (`network`, `ecs-app`), `tests/values` (merge và kiểm tra khóa), `tests/ci` (role CI và boundary). Dữ liệu
giả lập dùng chung: `tests/mocks/`.

`expect_failures` không trỏ được vào module con, nên các điều kiện chặn trong `modules/platform` chưa có test tự động; kết quả
thử tay ghi ở [test-log.md](test-log.md).
