variable "values" {
  description = "Decoded values.yml of the application root (examples/infra/ecs/values.yml). Every key of the schema in locals.tf is required; unknown keys fail the plan."
  type        = any
}

variable "network" {
  description = "Outputs of the network root (modules/network) the service runs in, read by the caller from that root's state."
  type = object({
    vpc_id             = string
    vpc_cidr_block     = string
    public_subnet_ids  = list(string)
    private_subnet_ids = list(string)
    security_group_ids = map(string)
  })
}
