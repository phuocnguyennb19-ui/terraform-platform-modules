# Bảo mật mặc định

| Thành phần | Mặc định |
|---|---|
| Account | `allowed_account_ids` của provider: plan/apply bị chặn nếu credential trỏ sai account |
| KMS | Một CMK cho mỗi environment, bật rotation, cho phép CloudWatch Logs dùng. Mọi module bên dưới dùng key này |
| VPC | Flow logs (mã hoá KMS); khóa default security group và NACL; không tự gán public IP; subnet database/intra không có route ra internet |
| Security group | Mặc định không có rule. Rule ingress từ `0.0.0.0/0` hoặc `::/0` làm plan thất bại, trừ khi đặt `allow_public_ingress = true` |
| ALB | Mặc định internal; ALB public bắt buộc có `certificate_arn`; TLS 1.3 policy; HTTP chuyển hướng sang HTTPS; `drop_invalid_header_fields`; desync mitigation `defensive`; SG chỉ egress vào VPC |
| EC2 | IMDSv2 bắt buộc (hop limit 1); EBS gp3 mã hoá; không public IP; không SSH key, truy cập qua SSM Session Manager |
| EKS | Endpoint private (endpoint public bắt buộc khai báo CIDR, cấm `0.0.0.0/0`); mã hoá secrets bằng KMS; control plane log; access entries thay cho aws-auth; IMDSv2 hop 1 trên node |
| ECS | ECS Exec log mã hoá; KMS cho ephemeral storage của Fargate; Container Insights. Service: Fargate trong private subnet, không public IP; image phải pin (cấm `:latest`); non-root, root filesystem read-only, drop ALL capabilities; `secrets` chỉ nhận ARN, execution role chỉ đọc đúng các ARN đó; SG riêng chỉ mở cho ALB; circuit breaker có rollback; autoscaling |
| RDS | Mã hoá storage; RDS tự quản lý master password trong Secrets Manager nên password không nằm trong state; IAM auth; không public; bắt buộc SSL (`rds.force_ssl`/`require_secure_transport`); backup tối thiểu 1 ngày; SG riêng chỉ mở port DB cho SG/CIDR được khai báo |
| S3 | Chặn toàn bộ public access; `BucketOwnerEnforced` (tắt ACL); SSE-KMS + bucket key; versioning; policy chặn non-TLS và TLS < 1.2; lifecycle xoá multipart dở dang và noncurrent version |
| ECR | Tag `IMMUTABLE`; scan on push; mã hoá KMS; lifecycle dọn image |
| IAM | Bắt buộc có trusted principal; GitHub OIDC cấm subject chứa wildcard; hỗ trợ `permissions_boundary_arn` |
| Lambda | X-Ray tracing; mã hoá biến môi trường và log group bằng KMS; log JSON; chỉ nhận policy JSON tối thiểu |
| Logs | Retention (`global.log_retention_days`) và KMS cho mọi log group |
| WAF | Giới hạn request theo IP; chặn IP xấu và mẫu khai thác đã biết; log che header `authorization` và `cookie` |
| CI của app | GitLab OIDC, không có key; role plan/deploy/push riêng cho từng app và environment, giới hạn theo tiền tố tên; role do app tạo phải mang permissions boundary mà app không sửa được (path `/ci/`) |

## Plan bị chặn khi

- role của workload gắn policy `AdministratorAccess`, `PowerUserAccess` hoặc `IAMFullAccess`;
- production có RDS mà `global.deletion_protection` là `false`;
- plan xoá hoặc tạo lại resource quan trọng, trong CI: `ci/plan-guard.sh` ở repo này; RDS, ECR, S3, KMS ở pipeline của app.
  Chạy lại với `ALLOW_CRITICAL_CHANGES=true` sau khi đã review.

`ecs_services.<key>.secrets` nhận cả ARN có khóa JSON (`...:secret:<tên>:<khóa>::`); execution role được quyền đọc secret và
giải mã bằng KMS key của stack. Secret dùng KMS key khác phải cấp thêm quyền.
