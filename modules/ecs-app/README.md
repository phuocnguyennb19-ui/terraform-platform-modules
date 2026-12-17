# modules/ecs-app

Một ECS Fargate service sau ALB, chạy trong VPC do `modules/network` tạo. Module chỉ ghép các module có sẵn, không có
resource riêng:

| Thành phần | Module |
|---|---|
| Schema `values.yml`: khóa thiếu/lạ, merge container lên `item_defaults.container`, kiểm tra offline | `../ecs-app-values` |
| Tên, tag | `../common` |
| CMK cho log group, ephemeral storage và ECR | `../kms` |
| ECR repo cho mỗi image `ecr/<repo>:<tag>` trong values (`<prefix>-<service>-<repo>-ecr`) | `../ecr` |
| Cluster (FARGATE / FARGATE_SPOT, Container Insights, ECS Exec log) | `../ecs` |
| ALB (HTTP 301 → HTTPS TLS 1.3, target group `ip`) | `../alb` |
| Task definition: container vào (ingress) + sidecar + log router FireLens | `../ecs-task-definition` |
| Service (private subnet, autoscaling CPU/memory, circuit breaker rollback) | `../ecs-service` |

Input:

- `values`: `values.yml` đã decode. Mọi khóa trong `schema` (`../ecs-app-values/locals.tf`) là bắt buộc, khóa lạ làm
  plan fail. File mẫu đủ khóa: `examples/template/ecs-app.values.yml`.
- `network`: output của root network (`vpc_id`, `vpc_cidr_block`, `public_subnet_ids`, `private_subnet_ids`,
  `security_group_ids`). Root gọi module đọc giá trị này từ state của network.

Security group của task:

- SG riêng do `ecs-service` tạo: chỉ nhận `container_port` từ SG của ALB; egress 443 và trong VPC.
- Thêm các SG của network ghi trong `network.task_security_groups`. Với `app`: egress 5432 tới `database`, và SG
  `vpce` chỉ mở 443 cho `app`, nên task cần `app` để pull image từ ECR và ghi log qua interface endpoint.

Guard (plan fail kèm thông báo): thiếu khóa hoặc khóa lạ; container thiếu `image` hoặc `user`; backend không `encrypt`/`use_lockfile`;
`aws_account_id` không phải 12 chữ số; image `ecr/` sai dạng hoặc tag `latest`; `service.ingress_container` không có trong `containers` hoặc
không có `container_port`; SG không tồn tại trong network; ALB public mà không có `certificate_arn`. Các guard của
`ecs-task-definition` cũng áp dụng: image phải pin, không chạy root, `depends_on` chỉ trỏ container trong task.

Image: `ecr/<repo>:<tag>` được thay bằng `<repository_url>:<tag>` của repo do module tạo; image khác (public, pin version)
giữ nguyên. Output `ecr_repository_urls` cho CI biết push vào đâu.

Ví dụ đầy đủ: `examples/infra/ecs/` (Dockerfile trong `docker/<repo>/`).
