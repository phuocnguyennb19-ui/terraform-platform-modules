# modules/ecs-app-values

Chỉ có logic, không tạo resource, không cần provider: đọc `values.yml` (đã decode) của một root ECS, kiểm tra schema
và trả về giá trị đã merge cho `modules/ecs-app`. Vì không cần provider nên template và mọi `values.yml` kiểm tra được
offline (`examples/template/check`, job CI `terraform:templates`).

- Schema: `local.schema` trong `locals.tf`. File mẫu đủ khóa: `examples/template/ecs-app.values.yml`.
- Mỗi container trong `containers` được merge lên `item_defaults.container`; `image` và `user` bắt buộc với mọi container.
- Precondition trên output `identity` (plan exit 1): thiếu khóa, khóa lạ, và các lỗi trong `local.errors`.
  Kiểm tra cần output của network (SG trong `network.task_security_groups`) nằm ở `modules/ecs-app`.

Output: `identity`, `sections`, `containers`, `ingress_container`, `log_router`, `image_refs`, `ecr_images`.

Đổi schema: sửa `local.schema`, sửa `examples/template/ecs-app.values.yml` và mọi `values.yml` dùng module.
