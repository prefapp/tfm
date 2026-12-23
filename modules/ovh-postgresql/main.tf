resource "ovh_cloud_project_database" "postgresql" {
  service_name           = local.service_name
  description            = var.name
  engine                 = "postgresql"
  version                = var.engine_version
  plan                   = var.plan
  flavor                 = lower(var.flavor)
  disk_size              = var.disk_size
  deletion_protection    = var.deletion_protection
  advanced_configuration = var.advanced_configuration
  backup_time            = var.backup_time
  backup_regions         = length(var.backup_regions) == 0 ? null : var.backup_regions
  maintenance_time       = var.maintenance_time

  dynamic "nodes" {
    for_each = range(local.node_count)
    content {
      region     = var.region
      network_id = try(one(local.network_openstack_ids), "")
      subnet_id  = try(one(local.selected_subnets).id, "")
    }
  }

  dynamic "ip_restrictions" {
    for_each = local.ip_restrictions
    content {
      ip          = ip_restrictions.value.ip
      description = ip_restrictions.value.description
    }
  }

  lifecycle {
    precondition {
      condition     = local.service_name != null
      error_message = "Could not find exactly one OVHcloud project. Check project_id or project_name; project_id takes precedence."
    }

    precondition {
      condition     = length(local.selected_networks) == 1 && length(local.network_openstack_ids) == 1 && length(local.selected_subnets) == 1
      error_message = "Could not resolve exactly one private network and subnet in region. Check that the ovh-network module has been applied and the name/CIDR/region match."
    }

    precondition {
      condition     = local.valid_offer
      error_message = "The selected PostgreSQL version, plan, region, flavor and disk size are not a stable private OVHcloud offer in the maintained catalogue."
    }

    precondition {
      condition     = length(var.backup_regions) == 0 || contains(var.backup_regions, var.region)
      error_message = "When backup_regions is set, it must include the database region."
    }

    precondition {
      condition     = length(distinct(concat([local.admin_secret_path], values(local.user_secret_paths), values(local.pool_secret_paths), local.prometheus_secret_paths))) == 1 + length(var.users) + length(var.connection_pools) + length(local.prometheus_secret_paths)
      error_message = "Every administrator, direct, pool and Prometheus OKMS secret path must be unique."
    }

    precondition {
      condition = alltrue([
        for user in values(var.users) : contains(keys(var.databases), user.database)
      ])
      error_message = "Every user must reference a database declared in databases."
    }

    precondition {
      condition = alltrue([
        for pool in values(var.connection_pools) :
        contains(keys(var.databases), pool.database) && (pool.user == null ? true : contains(keys(var.users), pool.user))
      ])
      error_message = "Every pool must reference a declared database and, when set, a declared user."
    }

    precondition {
      condition = alltrue([
        for extension in var.required_extensions : contains(local.supported_extensions, extension) &&
        lookup(local.extension_version_constraints, extension, true)
      ])
      error_message = "A required extension is not in the OVHcloud-supported catalogue or is not supported for the selected PostgreSQL version. Check the linked OVHcloud extension documentation."
    }
  }
}

resource "ovh_cloud_project_database_database" "database" {
  for_each = var.databases

  service_name = ovh_cloud_project_database.postgresql.service_name
  engine       = "postgresql"
  cluster_id   = ovh_cloud_project_database.postgresql.id
  name         = each.value
}

# OVHcloud maps the name "avnadmin" to the cluster's pre-existing administrator
# instead of creating a user, and resets its password.
resource "ovh_cloud_project_database_postgresql_user" "admin" {
  service_name   = ovh_cloud_project_database.postgresql.service_name
  cluster_id     = ovh_cloud_project_database.postgresql.id
  name           = "avnadmin"
  password_reset = var.admin_password_reset
}

resource "ovh_okms_secret" "admin" {
  okms_id = data.ovh_okms_resource.kms.id
  path    = local.admin_secret_path

  metadata = {
    max_versions             = 10
    deactivate_version_after = "0s"
    custom_metadata = merge(var.secret_custom_metadata, {
      managed_by = "ovh-postgresql"
      username   = ovh_cloud_project_database_postgresql_user.admin.name
      service    = var.name
      type       = "postgresql-admin"
    })
  }

  lifecycle {
    precondition {
      condition     = try(length(trimspace(ovh_cloud_project_database_postgresql_user.admin.password)) > 0, false)
      error_message = "OVHcloud did not return a password for avnadmin. Set or change admin_password_reset to generate credentials before storing the OKMS secret."
    }
  }

  version = {
    data = jsonencode({
      username = ovh_cloud_project_database_postgresql_user.admin.name
      password = ovh_cloud_project_database_postgresql_user.admin.password
    })
  }
}

resource "ovh_cloud_project_database_postgresql_user" "user" {
  for_each = var.users

  service_name   = ovh_cloud_project_database.postgresql.service_name
  cluster_id     = ovh_cloud_project_database.postgresql.id
  name           = each.value.name
  roles          = each.value.roles
  password_reset = each.value.password_reset
}

resource "ovh_okms_secret" "user" {
  for_each = var.users

  okms_id = data.ovh_okms_resource.kms.id
  path    = local.user_secret_paths[each.key]

  metadata = {
    max_versions             = 10
    deactivate_version_after = "0s"
    custom_metadata = merge(var.secret_custom_metadata, {
      database = ovh_cloud_project_database_database.database[each.value.database].name
      username = each.value.name
      service  = var.name
      type     = "postgresql-direct"
    })
  }

  lifecycle {
    precondition {
      condition     = try(length(trimspace(ovh_cloud_project_database_postgresql_user.user[each.key].password)) > 0, false)
      error_message = "OVHcloud did not return a password for this user. Set or change password_reset to generate credentials before storing the OKMS secret."
    }
  }

  version = {
    data = jsonencode({
      host     = local.direct_endpoint.domain
      port     = local.direct_endpoint.port
      username = ovh_cloud_project_database_postgresql_user.user[each.key].name
      password = ovh_cloud_project_database_postgresql_user.user[each.key].password
      database = var.databases[each.value.database]
    })
  }
}

resource "ovh_cloud_project_database_postgresql_connection_pool" "pool" {
  for_each = var.connection_pools

  service_name = ovh_cloud_project_database.postgresql.service_name
  cluster_id   = ovh_cloud_project_database.postgresql.id
  database_id  = ovh_cloud_project_database_database.database[each.value.database].id
  name         = each.value.name
  mode         = each.value.mode
  size         = each.value.size
  user_id      = each.value.user == null ? null : ovh_cloud_project_database_postgresql_user.user[each.value.user].id

  lifecycle {
    replace_triggered_by = [terraform_data.pool_user[each.key]]
  }
}

resource "terraform_data" "pool_user" {
  for_each = var.connection_pools

  triggers_replace = {
    user           = each.value.user
    user_id        = each.value.user == null ? null : try(ovh_cloud_project_database_postgresql_user.user[each.value.user].id, null)
    password_reset = try(var.users[each.value.user].password_reset, null)
  }
}

resource "ovh_okms_secret" "pool" {
  for_each = var.connection_pools

  okms_id = data.ovh_okms_resource.kms.id
  path    = local.pool_secret_paths[each.key]

  metadata = {
    max_versions             = 10
    deactivate_version_after = "0s"
    custom_metadata = merge(var.secret_custom_metadata, {
      database = var.databases[each.value.database]
      service  = var.name
      pool     = each.value.name
      type     = "postgresql-pool"
    })
  }

  version = {
    data = jsonencode({
      uri = ovh_cloud_project_database_postgresql_connection_pool.pool[each.key].uri
    })
  }
}

# Enabling the OVHcloud Prometheus endpoint resets the scrape user's password;
# destroying the resource disables the endpoint.
resource "ovh_cloud_project_database_prometheus" "prometheus" {
  count = var.prometheus.enabled ? 1 : 0

  service_name   = ovh_cloud_project_database.postgresql.service_name
  engine         = "postgresql"
  cluster_id     = ovh_cloud_project_database.postgresql.id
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

  service_name = ovh_cloud_project_database.postgresql.service_name
  engine       = "postgresql"
  cluster_id   = ovh_cloud_project_database.postgresql.id

  depends_on = [ovh_cloud_project_database.postgresql, ovh_cloud_project_database_prometheus.prometheus]
}

# Deliberately outside the deletion guards: the credentials can be regenerated,
# and disabling monitoring must not require lifting deletion protection.
resource "ovh_okms_secret" "prometheus" {
  count = var.prometheus.enabled ? 1 : 0

  okms_id = data.ovh_okms_resource.kms.id
  path    = local.prometheus_secret_path

  metadata = {
    max_versions             = 10
    deactivate_version_after = "0s"
    custom_metadata = merge(var.secret_custom_metadata, {
      managed_by = "ovh-postgresql"
      username   = ovh_cloud_project_database_prometheus.prometheus[0].username
      service    = var.name
      type       = "postgresql-prometheus"
    })
  }

  lifecycle {
    precondition {
      condition     = try(length(trimspace(ovh_cloud_project_database_prometheus.prometheus[0].password)) > 0, false)
      error_message = "OVHcloud did not return a Prometheus password. Set or change prometheus.password_reset to generate credentials before storing the OKMS secret."
    }

    precondition {
      condition     = length(local.prometheus_urls) > 0
      error_message = "OVHcloud returned no Prometheus targets for the PostgreSQL service."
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
}

data "ovh_cloud_project_database_certificates" "certificates" {
  service_name = ovh_cloud_project_database.postgresql.service_name
  engine       = "postgresql"
  cluster_id   = ovh_cloud_project_database.postgresql.id
}

data "ovh_okms_resource" "kms" {
  id = var.okms_id
}

check "deletion_protection" {
  assert {
    condition     = var.deletion_protection || contains(["discovery", "essential"], var.plan)
    error_message = "Disabling deletion_protection outside the discovery and essential plans risks deleting database data."
  }
}

resource "terraform_data" "deletion_guard" {
  for_each = merge(
    { for key, database in ovh_cloud_project_database_database.database : "database/${key}" => database.id },
    { for key, user in ovh_cloud_project_database_postgresql_user.user : "user/${key}" => user.id },
    { "admin-secret" = ovh_okms_secret.admin.path },
    { for key, secret in ovh_okms_secret.user : "user-secret/${key}" => secret.path },
    { for key, pool in ovh_cloud_project_database_postgresql_connection_pool.pool : "pool/${key}" => pool.id },
    { for key, secret in ovh_okms_secret.pool : "pool-secret/${key}" => secret.path }
  )

  triggers_replace = each.value
  input = {
    deletion_protection = var.deletion_protection
  }

  provisioner "local-exec" {
    when        = destroy
    interpreter = ["sh", "-c"]
    command     = "sh '${path.module}/scripts/deletion-guard.sh' '${self.input.deletion_protection}' 'Deletion protection is enabled; apply with deletion_protection = false before deleting managed PostgreSQL resources.'"
  }
}

resource "terraform_data" "secret_okms_deletion_guard" {
  for_each = merge(
    { "admin-secret" = jsonencode({ okms_id = var.okms_id, path = ovh_okms_secret.admin.path }) },
    { for key, secret in ovh_okms_secret.user : "user-secret/${key}" => jsonencode({ okms_id = var.okms_id, path = secret.path }) },
    { for key, secret in ovh_okms_secret.pool : "pool-secret/${key}" => jsonencode({ okms_id = var.okms_id, path = secret.path }) }
  )

  triggers_replace = each.value
  input = {
    deletion_protection = var.deletion_protection
  }

  provisioner "local-exec" {
    when        = destroy
    interpreter = ["sh", "-c"]
    command     = "sh '${path.module}/scripts/deletion-guard.sh' '${self.input.deletion_protection}' 'Deletion protection is enabled; apply with deletion_protection = false before changing the OKMS for managed secrets.'"
  }
}

resource "terraform_data" "deletion_guard_barrier" {
  input = var.deletion_protection

  depends_on = [terraform_data.deletion_guard, terraform_data.secret_okms_deletion_guard]

  provisioner "local-exec" {
    when        = destroy
    interpreter = ["sh", "-c"]
    command     = "sh '${path.module}/scripts/deletion-guard.sh' '${self.input}' 'Deletion protection is enabled; apply with deletion_protection = false before destroying this module.'"
  }
}
