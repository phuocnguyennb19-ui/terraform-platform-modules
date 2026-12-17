# modules/common

Universal module: đặt tên và tag chuẩn. Module không tạo resource nào, không cần provider và không chứa giá trị cấu hình: mọi input đến từ `values.yml` của application (`naming`, `global`) qua stack.

## Chức năng

- Tên: `<project>-<env_short>` (`env_short` từ `naming.environment_short`); `region_short` dùng cho tên duy nhất toàn cầu, ví dụ `ap-southeast-1` thành `apse1`.
- Tag chuẩn: `Project`, `Environment`, `Owner`, `CostCenter`, `DataClassification`, `ManagedBy` (+`Repository`); tag chuẩn không bị `tags` ghi đè.
- Giá trị theo environment nằm trong `environments.<env>` của `values.yml` và được merge bởi `modules/values`.

## Ví dụ

```hcl
module "common" {
  source      = "../modules/common"
  project     = "myapp"
  environment = "production"
  region      = "ap-southeast-1"
  owner       = "platform-team"

  environment_short   = "prod"
  cost_center         = "engineering"
  repository          = null
  data_classification = "confidential"
  tags                = {}
}

# module.common.context.name_prefix  => "prod-myapp"
# module.common.context.region_short => "apse1"
```

## Inputs

Input bắt buộc không có giá trị mặc định: stack truyền giá trị lấy từ `values.yml` của application (xem README gốc). Input "không" bắt buộc chỉ là tham chiếu tùy chọn (null/rỗng).

| Tên | Kiểu | Bắt buộc | Mô tả |
|---|---|---|---|
| `project` | `string` | **có** | Project or product name. Lowercase letters, digits and hyphens; used as the first segment of every resource name. |
| `environment` | `string` | **có** | Deployment environment: dev, staging or production (Environment tag). |
| `region` | `string` | **có** | AWS region, e.g. ap-southeast-1. Used for the short region code in globally unique names. |
| `owner` | `string` | **có** | Team or person accountable for the resources (Owner tag). |
| `environment_short` | `string` | **có** | Short environment code used in names, e.g. dev, stg, prod. |
| `cost_center` | `string` | **có** | Cost allocation code (CostCenter tag). |
| `repository` | `string` | không | Source repository that manages these resources (Repository tag). Null omits the tag. |
| `data_classification` | `string` | **có** | Default data classification tag: public, internal, confidential or restricted. |
| `tags` | `map(string)` | không | Additional tags merged over the standard tags. Standard tag keys cannot be overridden here. |

## Outputs

| Tên | Mô tả |
|---|---|
| `context` | Naming and tags shared by every component. |
| `name_prefix` | Resource name prefix: <project>-<env_short>. |
| `region_short` | Short region code, e.g. apse1. |
| `tags` | Standard tags merged with the caller's extra tags. |
