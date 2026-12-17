# Ví dụ: nginx

Mỗi thư mục con là một application độc lập: `values.yml` (toàn bộ giá trị) và `main.tf` (backend, provider, một lời gọi
module tới root repo). Mỗi bản bật một loại compute cùng các thành phần nó phụ thuộc, có state và VPC riêng.

| Thư mục | Compute | Thành phần đi kèm | Trạng thái |
|---|---|---|---|
| [`ecs/`](ecs/README.md) | ECS Fargate (task definition + service) | VPC (4 subnet), SG, ALB public (HTTPS), target group, autoscaling, IAM, ECR | Đã deploy và test trên emulator |
| `ec2/` | EC2 (nginx cài qua `user_data`) | VPC (4 subnet), SG, ALB public (HTTPS), target group instance + SG chỉ mở cho ALB | Bản nháp: plan trên emulator ra 39 resource tạo mới, chưa apply |
