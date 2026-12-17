# modules/iam

IAM role với trust policy rõ ràng.

Parent module: `terraform-aws-modules/iam/aws//modules/iam-role 6.12.0`.

## Mặc định an toàn

- Bắt buộc có ít nhất một trusted principal (service, role, GitHub OIDC hoặc statement tùy chỉnh).
- GitHub OIDC chỉ nhận subject chính xác; subject chứa wildcard bị từ chối.
- Hỗ trợ permissions boundary; max session 1 giờ.

## Ví dụ

```hcl
module "ci_role" {
  source               = "../modules/iam"
  name                 = "prod-myapp-ci-deploy-role"
  github_oidc_subjects = ["repo:my-org/my-repo:ref:refs/heads/main"]
  managed_policy_arns  = { ecr = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPowerUser" }
  permissions_boundary = "arn:aws:iam::333333333333:policy/workload-boundary"
}
```

## Inputs

Input bắt buộc không có giá trị mặc định: stack truyền giá trị lấy từ `values.yml` của application (xem README gốc). Input "không" bắt buộc chỉ là tham chiếu tùy chọn (null/rỗng).

| Tên | Kiểu | Bắt buộc | Mô tả |
|---|---|---|---|
| `name` | `string` | **có** | IAM role name. |
| `description` | `string` | không | Role description. |
| `path` | `string` | **có** | IAM path. |
| `trusted_services` | `list(string)` | không | AWS service principals allowed to assume the role, e.g. [\"ecs-tasks.amazonaws.com\"]. |
| `trusted_role_arns` | `list(string)` | không | IAM principals (roles/accounts) allowed to assume the role. |
| `trust_policy_permissions` | `any` | không | Extra trust policy statements (terraform-aws-modules/iam iam-role shape) for anything the shortcuts above do not cover. |
| `github_oidc_subjects` | `list(string)` | không | GitHub Actions OIDC subjects (e.g. repo:org/repo:ref:refs/heads/main). Non-empty enables GitHub OIDC trust. Wildcards are rejected. |
| `managed_policy_arns` | `map(string)` | không | Managed policies to attach (map of name => ARN). |
| `inline_policy_json` | `string` | không | Inline policy document (JSON, e.g. from aws_iam_policy_document). Null skips the inline policy. |
| `permissions_boundary` | `string` | không | Permissions boundary policy ARN. |
| `max_session_duration` | `number` | **có** | Maximum session duration in seconds (3600-43200). |
| `create_instance_profile` | `bool` | **có** | Also create an EC2 instance profile. |
| `tags` | `map(string)` | không | Tags applied to the role. |

## Outputs

| Tên | Mô tả |
|---|---|
| `role_name` | IAM role name. |
| `role_arn` | IAM role ARN. |
| `instance_profile_arn` | Instance profile ARN (null unless create_instance_profile). |
