locals {
  has_load_balancer = var.load_balancer != null

  ingress_rules = merge(
    local.has_load_balancer ? {
      load-balancer = {
        description                  = "Container port from the load balancer"
        from_port                    = var.container_port
        to_port                      = var.container_port
        ip_protocol                  = "tcp"
        referenced_security_group_id = var.load_balancer.security_group_id
      }
    } : {},
    {
      for idx, sg_id in var.allowed_security_group_ids : "sg-${idx}" => {
        description                  = "Container port from an allowed security group"
        from_port                    = var.container_port
        to_port                      = var.container_port
        ip_protocol                  = "tcp"
        referenced_security_group_id = sg_id
      }
    },
  )

  load_balancers = local.has_load_balancer ? {
    service = {
      container_name   = var.container_name
      container_port   = var.container_port
      target_group_arn = var.load_balancer.target_group_arn
    }
  } : {}
}
