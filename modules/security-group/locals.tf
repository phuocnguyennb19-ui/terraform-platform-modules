locals {
  public_ingress_keys = [
    for k, r in var.ingress_rules : k
    if r.cidr_ipv4 == "0.0.0.0/0" || r.cidr_ipv6 == "::/0"
  ]

  egress_rules = merge(
    var.allow_all_egress ? {
      all_ipv4 = {
        description = "All outbound IPv4"
        ip_protocol = "-1"
        cidr_ipv4   = "0.0.0.0/0"
      }
    } : {},
    var.egress_rules,
  )
}
