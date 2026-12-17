# Ties the state to its environment: planning another one on the same state would replace this
# resource, which prevent_destroy turns into an error. It also stops terraform destroy.
resource "terraform_data" "environment" {
  triggers_replace = var.environment

  lifecycle {
    prevent_destroy = true

    precondition {
      condition     = length(local.duplicates) == 0
      error_message = "infra/${var.environment}: ${join(", ", local.duplicates)} is set in more than one file."
    }

    precondition {
      condition     = length(local.missing) == 0
      error_message = "infra/${var.environment}: no file has the section ${join(", ", local.missing)}. To switch it off, keep the section with enabled: false."
    }
  }
}
