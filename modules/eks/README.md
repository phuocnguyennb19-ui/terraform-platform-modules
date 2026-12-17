# modules/eks

EKS cluster với managed node groups.

Parent module: `terraform-aws-modules/eks/aws 21.30.2`.

## Mặc định an toàn

- Endpoint private; endpoint public bắt buộc khai báo CIDR và cấm `0.0.0.0/0`.
- Mã hoá Kubernetes secrets bằng KMS; control plane log có retention.
- `authentication_mode = API` với access entries; IRSA bật. Thumbprint của OIDC provider dùng giá trị cố định (`oidc_thumbprints`), không lấy qua TLS lúc plan. IAM bỏ qua thumbprint với issuer của EKS.
- Node: AL2023, root volume gp3 mã hoá, IMDSv2 hop limit 1 (pod không đọc được credential của node).
- Add-on mặc định: coredns, kube-proxy, vpc-cni, eks-pod-identity-agent.

## Ví dụ

```hcl
module "eks" {
  source                   = "../modules/eks"
  name                     = "prod-myapp-eks"
  kubernetes_version       = "1.34"
  vpc_id                   = module.vpc.vpc_id
  subnet_ids               = module.vpc.private_subnet_ids
  control_plane_subnet_ids = module.vpc.intra_subnet_ids
  kms_key_arn              = module.kms.key_arn
  create_kms_key           = false
  node_groups = {
    general = {}
    batch   = { instance_types = ["c6i.xlarge"], min_size = 0, max_size = 10, desired_size = 0 }
  }
}
```

## Inputs

Input bắt buộc không có giá trị mặc định: stack truyền giá trị lấy từ `values.yml` của application (xem README gốc). Input "không" bắt buộc chỉ là tham chiếu tùy chọn (null/rỗng).

| Tên | Kiểu | Bắt buộc | Mô tả |
|---|---|---|---|
| `name` | `string` | **có** | EKS cluster name. |
| `kubernetes_version` | `string` | **có** | Kubernetes minor version. Pin it; upgrades are a deliberate change. |
| `vpc_id` | `string` | **có** | VPC of the cluster. |
| `subnet_ids` | `list(string)` | **có** | Private subnets for worker nodes. |
| `control_plane_subnet_ids` | `list(string)` | không | Subnets for the control plane ENIs (intra subnets). Null reuses subnet_ids. |
| `endpoint_public_access` | `bool` | **có** | Expose the API server endpoint publicly. Off by default; reach it through VPN, bastion or SSM. |
| `endpoint_public_access_cidrs` | `list(string)` | không | CIDRs allowed to reach the public endpoint. Must not be empty when the endpoint is public. |
| `enabled_log_types` | `list(string)` | **có** | Control plane log types sent to CloudWatch. |
| `log_retention_in_days` | `number` | **có** | Retention of the control plane log group. |
| `kms_key_arn` | `string` | không | Existing KMS key for envelope encryption of Kubernetes secrets and the control plane log group. Used when create_kms_key = false. |
| `create_kms_key` | `bool` | **có** | Create a dedicated KMS key for the cluster. Set false when passing kms_key_arn; a plain flag keeps count known at plan time even if the key is created in the same apply. |
| `oidc_thumbprints` | `list(string)` | **có** | Thumbprints recorded on the IRSA OIDC provider. IAM ignores them for EKS issuers; the default is the commonly used EKS issuer root CA thumbprint. |
| `deletion_protection` | `bool` | **có** | Protect the cluster from deletion. |
| `enable_cluster_creator_admin_permissions` | `bool` | **có** | Grant the identity that creates the cluster cluster-admin through an access entry. |
| `access_entries` | `any` | không | EKS access entries (terraform-aws-modules/eks shape). Preferred over aws-auth. |
| `addons` | `any` | không | EKS add-ons (terraform-aws-modules/eks shape), e.g. coredns, kube-proxy, vpc-cni, eks-pod-identity-agent. |
| `node_groups` | `any` | **có** | EKS managed node groups (eks_managed_node_groups attributes plus disk_size for the root volume). |
| `tags` | `map(string)` | không | Tags applied to the cluster and its resources. |

## Outputs

| Tên | Mô tả |
|---|---|
| `cluster_name` | EKS cluster name. |
| `cluster_arn` | EKS cluster ARN. |
| `cluster_endpoint` | API server endpoint. |
| `cluster_certificate_authority_data` | Base64 CA data for kubeconfig. |
| `oidc_provider_arn` | IRSA OIDC provider ARN. |
| `node_security_group_id` | Shared node security group ID. |
| `cluster_security_group_id` | Cluster security group ID. |
