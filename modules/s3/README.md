# modules/s3

S3 bucket với cấu hình bảo mật bật sẵn.

Parent module: `terraform-aws-modules/s3-bucket/aws 5.18.0`.

## Mặc định an toàn

- Chặn mọi public access; `BucketOwnerEnforced` (tắt ACL).
- SSE-KMS + bucket key (hoặc SSE-S3 khi `kms_key_arn = null`, bắt buộc với bucket nhận ALB access log).
- Policy chặn request không dùng TLS và TLS < 1.2.
- Versioning; lifecycle xoá multipart dở dang sau 7 ngày và noncurrent version theo cấu hình.

## Ví dụ

```hcl
module "artifacts" {
  source      = "../modules/s3"
  bucket_name = "prod-myapp-artifacts-apse1-333333333333-s3"
  kms_key_arn = module.kms.key_arn
}
```

## Inputs

Input bắt buộc không có giá trị mặc định: stack truyền giá trị lấy từ `values.yml` của application (xem README gốc). Input "không" bắt buộc chỉ là tham chiếu tùy chọn (null/rỗng).

| Tên | Kiểu | Bắt buộc | Mô tả |
|---|---|---|---|
| `bucket_name` | `string` | **có** | Globally unique bucket name (built by the caller from the naming convention). |
| `kms_key_arn` | `string` | không | KMS key for SSE-KMS. Null falls back to SSE-S3 (required for ALB access-log buckets). |
| `versioning` | `bool` | **có** | Enable object versioning. |
| `force_destroy` | `bool` | **có** | Allow destroying a non-empty bucket. Keep false outside dev. |
| `noncurrent_version_expiration_days` | `number` | **có** | Delete noncurrent object versions after this many days. |
| `abort_incomplete_multipart_upload_days` | `number` | **có** | Abort incomplete multipart uploads after this many days. |
| `lifecycle_rules` | `any` | không | Extra lifecycle rules (terraform-aws-modules/s3-bucket shape), appended to the defaults. |
| `logging_target_bucket` | `string` | không | Bucket receiving server access logs. Null disables access logging. |
| `attach_lb_log_delivery_policy` | `bool` | **có** | Allow ELB access-log delivery (use with kms_key_arn = null). |
| `policy` | `string` | không | Extra bucket policy JSON, merged with the TLS-only statements. |
| `object_lock_enabled` | `bool` | **có** | Enable S3 Object Lock (WORM). Cannot be disabled later. |
| `tags` | `map(string)` | không | Tags applied to the bucket. |

## Outputs

| Tên | Mô tả |
|---|---|
| `bucket_id` | Bucket name. |
| `bucket_arn` | Bucket ARN. |
| `bucket_regional_domain_name` | Regional domain name of the bucket. |
