# Nhật ký kiểm tra

Ghi lại kết quả tại thời điểm chạy: tên resource và đường dẫn trong các mục cũ là của thời điểm đó.

## 2026-12-17: sửa sau audit, chỉ với AWS giả lập

Terraform 1.17.3, AWS provider 6.75.0. Không apply ở đâu, kể cả emulator.

| Kiểm tra | Kết quả |
|---|---|
| `terraform test` | 13 đạt, 0 lỗi |
| `terraform validate`: root, `infra`, `app-standalone`, `nginx-ecs`, `nginx-ec2`, `infra/network`, `infra/ecs` | đạt |
| `examples/template/check` plan, `backend.sh --check` | đạt |
| Policy administrator, RDS production không có deletion protection, thiếu `ecs.yml` của infra, host wildcard, hai service cùng host không có priority | plan bị chặn đúng |
| Hai service có tên dài | target group khác tên |
| `ci` bật với một app | plan được |
| Root do `devops-ci-template` sinh ra: không image, có image, sai `ECS_SERVICE` | giữ nguyên values; chỉ thay image của đúng environment; bị chặn |
| Script push ECR với docker giả, chạy hai lần | push một lần, lần hai dùng lại digest |

Chưa kiểm tra: policy IAM và WAF trên AWS thật, phát hiện rollback của ECS, pipeline GitLab thật.

## 2026-12-16: mẫu tên mới trên AWS emulator

Infra `dev`, `staging`, `production` (46/46/66 resource, trước khi tách file) và app trên cluster chung (18 mỗi
environment): apply xong, plan lại đều `No changes`. Task của app không chạy vì image mẫu không tồn tại.
Chưa apply trên AWS thật.

## Kiểm tra đã chạy (2026-12-08, Terraform 1.5.7, AWS provider 6.75.0)

| Lệnh | Kết quả |
|---|---|
| `terraform fmt -recursive -check` | exit 0 |
| `terraform init -backend=false && terraform validate` tại entry module (root repo) | `Success! The configuration is valid.` |
| Lệnh trên tại `examples/nginx/ecs`, `examples/nginx/ec2`, `examples/application/infra/dev`, `staging`, `production` | `Success! The configuration is valid.` |
| `trivy config --severity HIGH,CRITICAL` (production) | Phần cấu hình của repo còn 3 finding được chấp nhận: ALB public (có chủ đích, bắt buộc TLS), egress của EKS node (mặc định upstream, cần để pull image), egress HTTPS `0.0.0.0/0` của SG `app` (gọi AWS API). Các finding khác nằm trong thư mục `examples/` của module upstream, không được deploy |

### Deploy thử trên AWS emulator (2026-12-08)

Emulator: `AWS/Emulator` (`aws-emulator:local`, `https://127.0.0.1:9297`, account `000000000000`). Harness đặt ngoài
repo: bản sao `main.tf` của application với provider trỏ vào emulator và backend local, gọi module từ checkout này. Bản sao `values.yml` của harness chỉ đổi `aws_account_id: "000000000000"` và `s3_buckets: {}`. Riêng production dùng thêm một cert tự ký đã
import vào ACM của emulator, thay cho ARN mẫu.

| Environment | Resource trong state | Plan lại sau apply |
|---|---|---|
| dev | KMS, VPC, SG, ECS cluster + service `myapp-dev-api`, RDS, ECR | chỉ còn `port` của RDS |
| staging | như dev + ALB internal, target group, rule cho listener, service `myapp-stg-api` được publish qua ALB | chỉ còn `port` của RDS |
| production | 141 resource: 3 AZ / 3 NAT, EKS + node group, ALB public HTTPS (TLS 1.3), ECS (enhanced, 3–10 task), RDS Multi-AZ, CloudWatch | `port` của RDS và `url` của OIDC provider |

Diff còn lại đều do emulator: emulator gán port ngẫu nhiên cho endpoint RDS, và issuer OIDC của emulator có port
(`127.0.0.1:9297/id/...`) nên provider không chuẩn hoá được tiền tố `https://`. Issuer thật của EKS không có port.

Đã kiểm tra các guard bằng `plan` (đều exit 1 với đúng thông báo lỗi): image `:latest`, container chạy root, SG mở
`0.0.0.0/0`, ALB public không có TLS, sai account (`AWS account ID not allowed`).

Lỗi thật được phát hiện qua deploy thử và đã sửa:
- `modules/s3`, `modules/eks`, `modules/ecs`: điều kiện phụ thuộc giá trị chỉ biết sau apply (ARN KMS, VPC ID) khiến
  `count` không xác định. Đã thay bằng cấu trúc cố định hoặc cờ tường minh.
- `modules/eks`: thumbprint của OIDC provider là thuộc tính optional + computed, nên được đặt giá trị cố định để tránh
  diff lặp lại.
- `modules/ecs`: tên service và task family chưa theo naming convention (đã sửa thành `<prefix>-<key>`).
- ECS được tách thành 3 child module: `ecs` (cluster), `ecs-task-definition` và `ecs-service`. Đã deploy lại trên
  emulator cho cả 3 environment. Task definition `myapp-<env>-api:2` gồm role `-exec`/`-task`, non-root, read-only,
  drop ALL. Service chạy với SG chỉ mở cho ALB và autoscaling 3–10 ở production. Plan lại không còn diff nào của ECS.
- `modules/kms`: thiếu statement cho Fargate ephemeral storage (lỗi này emulator không phát hiện được).

- Chuyển toàn bộ giá trị sang `values.yml` của application (repo module không còn giá trị nào): plan trên emulator cho
  cả 3 environment không đổi resource nào ngoài 2 diff của emulator ở trên, tức là giá trị cũ (profile, default của
  module, tfvars) được giữ nguyên. Guard đã kiểm tra bằng `plan` (exit 1): khóa lạ trong `environments.dev.vpc`
  (`cidrr`), ở item (`ecs_services.api.cpuu`), khóa cấp cao nhất sai tên (`cloudwatchh`), thiếu khóa cấp cao nhất
  (`kms.rotation_period_in_days`), thiếu `owner`, thiếu khối `environments.dev`.
- Chuyển sang entry module (`modules/platform` + root nhận `values`): application chỉ còn `main.tf` một lời gọi module.
  Trên emulator, block `moved` (`module.platform` → `module.<app>.module.platform`) chuyển state của cả 4 root
  (nginx 64, dev 67, staging 78, production 139 resource), không tạo lại resource nào. Application đã deploy bằng bản
  cũ cần đúng block `moved` đó khi nâng `ref`.

Giới hạn của emulator: S3 bucket không test được, vì AWS provider 6.x đọc tag bucket qua S3 Control với hostname có
account làm tiền tố (`000000000000.127.0.0.1`), không phân giải được.

Chưa kiểm tra: `plan`/`apply` trên AWS thật.
