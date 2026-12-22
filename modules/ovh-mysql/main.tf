resource "ovh_cloud_project_database" "mysql" {
  service_name           = local.service_name
  description            = var.name
  engine                 = "mysql"
  version                = var.engine_version
  plan                   = var.plan
  flavor                 = var.flavor
  disk_size              = var.disk_size
  advanced_configuration = var.advanced_configuration
  backup_time            = var.backup_time
  maintenance_time       = var.maintenance_time
  backup_regions         = var.backup_regions
  deletion_protection    = var.deletion_protection

  dynamic "nodes" {
    for_each = local.node_ranges
    content {
      region     = var.region
      network_id = var.use_private_network ? try(one(local.network_openstack_ids), null) : null
      subnet_id  = var.use_private_network ? try(one(local.selected_subnets).id, null) : null
    }
  }

  dynamic "ip_restrictions" {
    for_each = local.effective_ip_restrictions
    content {
      ip          = ip_restrictions.value.ip
      description = ip_restrictions.value.description
    }
  }

  lifecycle {
    precondition {
      condition     = local.service_name != null
      error_message = "Could not find exactly one OVHcloud Public Cloud project."
    }

    precondition {
      condition     = length(local.mysql_engines) == 1
      error_message = "MySQL is not present in the selected project's current database capabilities."
    }

    precondition {
      condition = try(
        length(local.mysql_engines) == 1 && contains(one(local.mysql_engines).versions, var.engine_version),
        false
      )
      error_message = "The requested MySQL version is not available in the selected project's current database capabilities."
    }

    precondition {
      condition     = contains([for plan in local.mysql_plans : plan.name], var.plan)
      error_message = "The requested MySQL plan is not present in the selected project's current database capabilities."
    }

    precondition {
      condition     = length(local.mysql_flavors) == 1
      error_message = "The requested flavor is not present in the selected project's current database capabilities."
    }

    precondition {
      condition     = !var.use_private_network || (var.network_name != null && var.subnet_cidr != null)
      error_message = "Set network_name and subnet_cidr when use_private_network is true."
    }

    precondition {
      condition     = !var.use_private_network || length(local.selected_networks) == 1
      error_message = "Could not find exactly one private network matching network_name in the selected project."
    }

    precondition {
      condition     = !var.use_private_network || length(local.network_openstack_ids) == 1
      error_message = "The selected private network has no unique regional OpenStack ID for network_region."
    }

    precondition {
      condition     = !var.use_private_network || length(local.selected_subnets) == 1
      error_message = "Could not find exactly one subnet matching subnet_cidr in the selected network and network_region."
    }

    precondition {
      condition     = var.backup_regions == null ? true : contains(var.backup_regions, var.region)
      error_message = "backup_regions must include the MySQL node region."
    }

    precondition {
      condition     = length(local.effective_ip_restrictions) > 0
      error_message = "At least one IP restriction is required. The OVH provider may omit an empty list and preserve prior access rules; set explicit CIDRs when private networking is disabled."
    }
  }
}

resource "ovh_cloud_project_database_database" "databases" {
  for_each = toset(var.databases)

  service_name = local.service_name
  engine       = "mysql"
  cluster_id   = ovh_cloud_project_database.mysql.id
  name         = each.value
}

resource "terraform_data" "database_deletion_guard" {
  for_each = ovh_cloud_project_database_database.databases

  input = {
    deletion_protection = var.deletion_protection
    database_id         = each.value.id
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      if [ "${self.input.deletion_protection}" = "true" ]; then
        printf '%s\n' 'Refusing to delete a MySQL database because deletion_protection is enabled.' >&2
        exit 1
      fi
    EOT
  }
}

resource "ovh_cloud_project_database_user" "admin" {
  service_name   = local.service_name
  engine         = "mysql"
  cluster_id     = ovh_cloud_project_database.mysql.id
  name           = "avnadmin"
  password_reset = var.admin_password_reset
}

resource "ovh_okms_secret" "admin" {
  okms_id = data.ovh_okms_resource.kms.id
  path    = local.admin_secret_path

  metadata = {
    max_versions             = 10
    deactivate_version_after = "0s"
    custom_metadata = {
      managed_by = "ovh-mysql"
      service    = var.name
      username   = "avnadmin"
    }
  }

  version = {
    data = jsonencode({
      username = ovh_cloud_project_database_user.admin.name
      password = ovh_cloud_project_database_user.admin.password
    })
  }
}

# Enabling the OVHcloud Prometheus endpoint resets the scrape user's password;
# destroying the resource disables the endpoint.
resource "ovh_cloud_project_database_prometheus" "prometheus" {
  count = var.prometheus.enabled ? 1 : 0

  service_name   = local.service_name
  engine         = "mysql"
  cluster_id     = ovh_cloud_project_database.mysql.id
  password_reset = var.prometheus.password_reset

  # Provider v2.25.0 keeps the old password known while planning a password_reset
  # update, so OKMS would plan stale credentials. Replacing the endpoint instead
  # leaves the new password unknown until apply.
  lifecycle {
    replace_triggered_by = [terraform_data.prometheus_password_reset[count.index]]
  }
}

resource "terraform_data" "prometheus_password_reset" {
  count = var.prometheus.enabled ? 1 : 0

  input = var.prometheus.password_reset
}

# Targets are read after the service and endpoint changes are applied, so scaling
# the service publishes the new node targets in the same apply. The resource is
# only refreshed before the service update and would keep the old topology.
data "ovh_cloud_project_database_prometheus" "prometheus" {
  count = var.prometheus.enabled ? 1 : 0

  service_name = local.service_name
  engine       = "mysql"
  cluster_id   = ovh_cloud_project_database.mysql.id

  depends_on = [ovh_cloud_project_database.mysql, ovh_cloud_project_database_prometheus.prometheus]
}

# Deliberately outside the destroy guards: the credentials can be regenerated,
# and disabling monitoring must not require lifting deletion protection.
resource "ovh_okms_secret" "prometheus" {
  count = var.prometheus.enabled ? 1 : 0

  okms_id = data.ovh_okms_resource.kms.id
  path    = local.prometheus_secret_path

  metadata = {
    max_versions             = 10
    deactivate_version_after = "0s"
    custom_metadata = {
      managed_by = "ovh-mysql"
      service    = var.name
      username   = ovh_cloud_project_database_prometheus.prometheus[0].username
      type       = "mysql-prometheus"
    }
  }

  version = {
    data = jsonencode({
      url      = try(local.prometheus_urls[0], null)
      urls     = join(",", local.prometheus_urls)
      username = ovh_cloud_project_database_prometheus.prometheus[0].username
      password = ovh_cloud_project_database_prometheus.prometheus[0].password
    })
  }

  lifecycle {
    precondition {
      condition     = local.prometheus_secret_path != local.admin_secret_path
      error_message = "prometheus.secret_path must differ from the administrator secret path."
    }

    precondition {
      condition     = try(length(trimspace(ovh_cloud_project_database_prometheus.prometheus[0].password)) > 0, false)
      error_message = "OVHcloud did not return a Prometheus password. Set or change prometheus.password_reset to generate credentials before storing the OKMS secret."
    }

    precondition {
      condition     = length(local.prometheus_urls) > 0
      error_message = "OVHcloud returned no Prometheus targets for the MySQL service."
    }
  }
}

resource "terraform_data" "mysql_deletion_guard" {
  input = {
    deletion_protection = var.deletion_protection
    mysql_id            = ovh_cloud_project_database.mysql.id
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      if [ "${self.input.deletion_protection}" = "true" ]; then
        printf '%s\n' 'Refusing to delete the MySQL service because deletion_protection is enabled.' >&2
        exit 1
      fi
    EOT
  }
}

resource "terraform_data" "admin_secret_deletion_guard" {
  input = {
    deletion_protection = var.deletion_protection
    secret_path         = ovh_okms_secret.admin.path
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      if [ "${self.input.deletion_protection}" = "true" ]; then
        printf '%s\n' 'Refusing to delete the MySQL administrator secret because deletion_protection is enabled.' >&2
        exit 1
      fi
    EOT
  }
}

check "deletion_protection_recommendation" {
  assert {
    condition     = var.deletion_protection || contains(["essential", "discovery"], var.plan)
    error_message = "OVHcloud deletion protection is disabled for a multi-node MySQL plan."
  }
}
