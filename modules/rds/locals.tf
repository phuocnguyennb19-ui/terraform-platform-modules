locals {
  # PostgreSQL majors are "17"; MySQL majors are "8.0".
  version_parts        = split(".", var.engine_version)
  derived_major        = var.engine == "mysql" ? join(".", slice(local.version_parts, 0, min(2, length(local.version_parts)))) : local.version_parts[0]
  major_engine_version = coalesce(var.major_engine_version, local.derived_major)

  engine_settings = {
    postgres = {
      family      = "postgres${local.major_engine_version}"
      port        = 5432
      log_exports = ["postgresql", "upgrade"]
      parameters = [
        { name = "rds.force_ssl", value = "1", apply_method = "pending-reboot" },
        { name = "log_min_duration_statement", value = "1000", apply_method = "immediate" },
      ]
    }
    mysql = {
      family      = "mysql${local.major_engine_version}"
      port        = 3306
      log_exports = ["error", "slowquery"]
      parameters = [
        { name = "require_secure_transport", value = "ON", apply_method = "immediate" },
      ]
    }
  }

  engine = local.engine_settings[var.engine]
}
