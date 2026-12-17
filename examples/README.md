# examples

| Thư mục | Dùng khi | Trạng thái |
|---|---|---|
| [`app-shared-cluster/`](app-shared-cluster/value.yml) | Trường hợp chính: app chạy trên cluster chung của `infra/`. Repo app chỉ cần file này ở `terraform/value.yml`, CI render phần còn lại | Đã apply trên emulator (2026-12-16) |
| [`app-standalone/`](app-standalone/main.tf) | App tự có VPC, ALB, cluster; một root cho cả 3 environment | Chỉ `validate` và plan giả lập |
| [`nginx-ecs/`](nginx-ecs/README.md) | nginx trên ECS Fargate: VPC riêng, ALB public (HTTPS), autoscaling, IAM, ECR | Đã apply trên emulator với tên cũ (2026-12-09) |
| `nginx-ec2/` | nginx trên EC2 (cài qua `user_data`), ALB public (HTTPS) | Bản nháp: mới plan, chưa apply |
| [`values.full.yml`](values.full.yml) | Tra cứu: đủ mọi khóa của entry module, kèm chú thích; `app-standalone/` dùng chính file này | CI kiểm tra với schema |
| [`infra/`](infra/network/README.md), [`template/`](template/README.md) | Hai module `network` và `ecs-app` (cách dựng cũ, sẽ gộp vào `modules/platform`). Khác với `infra/` ở root repo | Giữ cho `.gitlab-ci.yml` |
