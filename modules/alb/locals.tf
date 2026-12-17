locals {
  https_enabled = var.certificate_arn != null

  not_found = {
    fixed_response = {
      content_type = "text/plain"
      message_body = "Not Found"
      status_code  = "404"
    }
  }

  # Same key as the plain HTTP listener: adding a certificate changes its default action in place,
  # instead of replacing the listener together with the rules of every application.
  redirect_listener = {
    http = {
      port     = 80
      protocol = "HTTP"
      redirect = {
        port        = "443"
        protocol    = "HTTPS"
        status_code = "HTTP_301"
      }
    }
  }
  https_listener = {
    https = merge(local.not_found, {
      port            = 443
      protocol        = "HTTPS"
      certificate_arn = var.certificate_arn
      ssl_policy      = var.ssl_policy
      rules           = var.listener_rules
    })
  }
  http_listener = {
    http = merge(local.not_found, {
      port     = 80
      protocol = "HTTP"
      rules    = var.listener_rules
    })
  }

  # Single-key for-expressions keep each branch type-consistent, so merge() can combine them.
  listeners = merge(
    { for k, v in local.redirect_listener : k => v if var.create_default_listeners && local.https_enabled },
    { for k, v in local.https_listener : k => v if var.create_default_listeners && local.https_enabled },
    { for k, v in local.http_listener : k => v if var.create_default_listeners && !local.https_enabled },
    var.listeners,
  )

  listener_ports = local.https_enabled ? [80, 443] : [80]

  ingress_rules = merge([
    for port in local.listener_ports : {
      for idx, cidr in var.ingress_cidr_blocks : "tcp-${port}-${idx}" => {
        from_port   = port
        to_port     = port
        ip_protocol = "tcp"
        cidr_ipv4   = cidr
        description = "Listener ${port} from ${cidr}"
      }
    }
  ]...)
}
