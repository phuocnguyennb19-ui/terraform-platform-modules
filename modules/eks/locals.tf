locals {
  # Every node group gets an encrypted gp3 root volume and IMDSv2 with hop limit 1,
  # which keeps pods away from node credentials. disk_size feeds the root volume.
  node_groups = {
    for k, v in var.node_groups : k => merge(
      { for attr, val in v : attr => val if attr != "disk_size" },
      {
        iam_role_permissions_boundary = var.permissions_boundary
        block_device_mappings = {
          xvda = {
            device_name = "/dev/xvda"
            ebs = {
              volume_size           = v.disk_size
              volume_type           = "gp3"
              encrypted             = true
              delete_on_termination = true
            }
          }
        }
        metadata_options = {
          http_endpoint               = "enabled"
          http_tokens                 = "required"
          http_put_response_hop_limit = 1
        }
      },
    )
  }
}
