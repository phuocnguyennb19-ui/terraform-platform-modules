# examples/template

File mẫu `values.yml` cho từng module. Mỗi file có **đủ mọi khóa** module đọc, kèm chú thích: khóa nào bắt buộc,
giá trị hợp lệ, giá trị mặc định cho production. Chưa biết module cần gì thì mở file ở đây.

| File | Module tạo resource | Schema (khóa hợp lệ, kiểm tra) | Root ví dụ |
|---|---|---|---|
| `network.values.yml` | `modules/network`: VPC, subnet 4 tầng × AZ, NAT, NACL, security group, VPC endpoint, flow log | `modules/network-values` | `examples/infra/network` |
| `ecs-app.values.yml` | `modules/ecs-app`: ECR, KMS, ECS cluster, ALB, task definition (nhiều container, FireLens), service | `modules/ecs-app-values` | `examples/infra/ecs` |
| `../values.full.yml` | entry module `./main.tf` (`modules/values` + `modules/platform`): mọi environment trong một file | `modules/values` | `examples/app-standalone` |

## Đọc file mẫu

- Mọi khóa trong file là một phần của schema. Thiếu khóa, hoặc thêm khóa không có trong mẫu (gõ sai), thì
  `terraform plan` dừng và báo tên khóa.
- `required`: không được để `null`, phải điền. `<...>`: placeholder phải thay. Account `123456789012` là giả.
- `item_defaults.<loại>`: mẫu cho mỗi phần tử của một danh sách (container, security group, rule, NACL rule...).
  Phần tử được merge lên mẫu, nên chỉ ghi khóa khác mẫu; khóa không có trong mẫu là lỗi.
- `provider.endpoint: null` là AWS thật. Emulator trên máy dùng `https://127.0.0.1:9297` (xem `examples/infra/*/values.yml`);
  CI từ chối chạy khi endpoint khác `null`.

## Dùng

```bash
cp -r examples/infra/ecs examples/infra/<service>        # main.tf + docker/
cp examples/template/ecs-app.values.yml examples/infra/<service>/values.yml
# sửa values.yml, rồi:
cd examples/infra/<service> && ../backend.sh && terraform init && terraform plan
```

## Giữ template đúng với module

`check/` plan cả ba file với schema của chúng. Module schema không tạo resource, không cần provider hay credentials:

```bash
cd examples/template/check && terraform init -backend=false && terraform plan
```

CI chạy lệnh này ở job `terraform:templates`. Đổi schema (thêm, bớt, đổi tên khóa) mà không sửa template, hoặc ngược
lại, thì job fail. Thêm module mới có schema riêng: thêm file mẫu và một khối `module` trong `check/main.tf`.
