# modules/values

Module chỉ chứa logic: render `values.yml` của application (đã `yamldecode`) cho một environment và trả về giá trị đã
resolve cho stack. Không tạo resource, không cần provider, không chứa giá trị cấu hình. Thứ duy nhất module giữ là
schema: danh sách section, collection và template hợp lệ.

## Chức năng

- Hai tầng, tầng sau thắng: cấp cao nhất của file → `environments.<env>`.
- Section (`global`, `naming`, `kms`, `vpc`, `alb`, `ecs`, `eks`, `cloudwatch`): `merge(top[s], environments.<env>[s])`, merge một cấp.
  `global`, `naming`, `vpc` bắt buộc. Section tùy chọn không có ở cấp cao nhất được trả về dạng tắt: `enabled = false`,
  các khóa khác `null` (danh sách khóa nằm trong `local.optional_sections`).
- Collection không có trong file là `{}`. Template `item_defaults.<loại>` chỉ bắt buộc khi collection đó có item
  (`security_group_rule` khi có security group).
- `item_defaults.<loại>`: merge cùng 2 tầng như section.
- Collection (`security_groups`, `ecs_services`, `rds_instances`, ...): merge theo key giữa 2 tầng, sau đó mỗi item được
  merge lên template `item_defaults` tương ứng. Rule ingress/egress của security group dùng `item_defaults.security_group_rule`.
  `alb_listeners`, `alb_target_groups`, `eks_access_entries`, `eks_addons` không có template (shape của parent module).
- Precondition (plan exit 1): thiếu khối `environments.<env>`; thiếu section bắt buộc; thiếu template của collection có
  item; `environments.<env>` khai báo section tùy chọn không có ở cấp cao nhất; khóa cấp cao nhất lạ; khóa trong `environments.<env>`, item, rule hoặc `item_defaults` không có ở cấp cao nhất; thiếu
  `aws_account_id`/`region`/`project`/`owner`; `aws_account_id` không phải chuỗi 12 chữ số. Thuộc tính còn thiếu bên
  trong một section bị biến có kiểu chặt của stack chặn.

## Ví dụ

```hcl
module "values" {
  source      = "git::https://git.example.com/platform/terraform-aws-platform.git//modules/values?ref=v1.0.0"
  values      = yamldecode(file("${path.module}/values.yml"))
  environment = "production"
}

# module.values.sections.vpc.az_count             => 3 (environments.production.vpc)
# module.values.collections.ecs_services.api.cpu  => 512 (item trong environments.production)
# module.values.collections.ecs_services.api.user => "1000:1000" (item_defaults.ecs_service)
```

Thêm section hoặc collection mới: đăng ký tên trong `locals.tf` (`sections`, `collections`, `item_templates`), rồi thêm
khóa vào `values.yml` của mọi application.

## Inputs

| Tên | Kiểu | Bắt buộc | Mô tả |
|---|---|---|---|
| `values` | `any` | **có** | Decoded application values file (values.yml): shared sections, collections and item_defaults at the top level, per-environment overrides under environments.<env>. |
| `environment` | `string` | **có** | Environment to render: dev, staging or production. Selects environments.<env> in the values file. |

## Outputs

| Tên | Mô tả |
|---|---|
| `identity` | aws_account_id, region, project and owner (environments.<env> wins over the top level). |
| `environment_short` | Short environment code from naming.environment_short. |
| `sections` | Resolved sections: global, naming, kms, vpc, alb, ecs, eks, cloudwatch. |
| `collections` | Resolved collections; every item merged over its item_defaults template. |
