# modules/ecr

ECR private repository.

Parent module: `terraform-aws-modules/ecr/aws 3.2.1`.

## Mặc định an toàn

- Tag `IMMUTABLE`; scan on push.
- Mã hoá KMS (AES256 khi không có key).
- Lifecycle: xoá image untagged sau N ngày, giữ N image có tag gần nhất.
- Repository policy chỉ được tạo khi có ARN đọc/ghi.

## Ví dụ

```hcl
module "api_repo" {
  source                 = "../modules/ecr"
  name                   = "prod-myapp-api-ecr"
  kms_key_arn            = module.kms.key_arn
  read_write_access_arns = [module.ci_role.role_arn]
}
```

## Inputs

Input bắt buộc không có giá trị mặc định: stack truyền giá trị lấy từ `values.yml` của application (xem README gốc). Input "không" bắt buộc chỉ là tham chiếu tùy chọn (null/rỗng).

| Tên | Kiểu | Bắt buộc | Mô tả |
|---|---|---|---|
| `name` | `string` | **có** | Repository name, e.g. <project>/<service>. |
| `kms_key_arn` | `string` | không | KMS key for image encryption. Null uses AES256. |
| `force_delete` | `bool` | **có** | Delete the repository even if it contains images. Keep false outside dev. |
| `untagged_expiry_days` | `number` | **có** | Expire untagged images after this many days. |
| `keep_tagged_images` | `number` | **có** | Number of most recent tagged images to keep. |
| `read_access_arns` | `list(string)` | không | IAM principal ARNs allowed to pull images. |
| `read_write_access_arns` | `list(string)` | không | IAM principal ARNs allowed to push and pull images (CI roles). |
| `tags` | `map(string)` | không | Tags applied to the repository. |

## Outputs

| Tên | Mô tả |
|---|---|
| `repository_arn` | Repository ARN. |
| `repository_url` | Repository URL for docker push/pull. |
