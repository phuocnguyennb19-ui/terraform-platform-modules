# Merges every YAML file of <environment>/ into one values object.

locals {
  files = {
    for f in fileset("${path.module}/${var.environment}", "*.{yml,yaml}") :
    f => yamldecode(file("${path.module}/${var.environment}/${f}"))
  }
  values = merge(values(local.files)...)

  # merge() keeps only the last file that sets a key, so a key may be in one file only.
  keys       = flatten([for f, v in local.files : keys(v)])
  duplicates = [for k in distinct(local.keys) : k if length([for x in local.keys : x if x == k]) > 1]

  # A section left out means "off", so a lost file would plan the removal of what it configures.
  # To switch one off on purpose, keep the section with enabled: false.
  missing = setsubtract(["kms", "vpc", "alb", "ecs"], local.keys)
}
