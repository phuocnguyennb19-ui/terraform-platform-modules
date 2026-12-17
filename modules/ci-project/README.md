# modules/ci-project

Quyền của pipeline GitLab của **một** app trong **một** environment. `modules/platform` gọi module này cho từng item của
`ci_projects`, chỉ trong stack infra. Cách dùng: [docs/shared-infra.md](../../docs/shared-infra.md).

| Resource (path `/ci/`) | Quyền |
|---|---|
| `<env>-<project>-ci-plan-role` | Đọc resource và state của app, ghi object `.tflock` |
| `<env>-<project>-ci-deploy-role` | Như trên, cộng tạo/sửa/xoá resource tên `<env>-<project>-*` và rule của app trên ALB chung |
| `<env>-<project>-ci-push-role` | Push image vào ECR repository `<env>-<project>-*` |
| `<env>-<project>-boundary-policy` | Mức tối đa của mọi role do app tạo: không có quyền IAM, không assume role khác |

- Trust policy: đúng `gitlab_project_path` và các ref trong `refs`. GitLab không gửi tên environment trong `sub`, nên job nào
  chạy trên các ref đó cũng lấy được cả ba role: phải protect nhánh và tag.
- Role deploy chỉ tạo được role khi gắn boundary, và không gỡ được boundary. Resource trong path `/ci/` nằm ngoài tầm của nó.
- Chưa có quyền cho EC2, EKS. Chưa chạy với AWS thật.

Output: `arns` (`plan`, `deploy`, `push`, `boundary`) và `policy_sizes` (IAM giới hạn 10240 và 6144 ký tự).
