# Provider mocks exercise the module without cloud credentials or API access.

# A valid baseline: every run plans successfully unless it overrides one input.
variables {
  project_name   = "test-project"
  name           = "test"
  region         = "GRA"
  network_name   = "private"
  subnet_cidr    = "10.20.0.0/16"
  engine_version = "18"
  plan           = "discovery"
  flavor         = "b3-4"
  disk_size      = 80
  databases      = {}
  users          = {}
  okms_id        = "okms-123"
}

mock_provider "ovh" {
  mock_data "ovh_cloud_projects" {
    defaults = {
      projects = [{
        project_id    = "project-id"
        service_name  = "service-name"
        project_name  = "test-project"
        description   = "Test project"
        access        = "full"
        creation_date = "2024-01-01T00:00:00Z"
        expiration    = null
        manual_quota  = false
        order_id      = 1
        plan_code     = "project.2018"
        status        = "ok"
        unleash       = false
        iam           = { display_name = "test-project", id = "project-id", tags = {}, urn = "urn:v1:eu:resource:publicCloudProject:project-id" }
      }]
    }
  }

  mock_data "ovh_cloud_project_network_privates" {
    defaults = {
      networks = [{
        id      = "network-id"
        name    = "private"
        status  = "ACTIVE"
        type    = "private"
        vlan_id = 1
        regions = [
          { openstack_id = "openstack-network-gra", region = "GRA", status = "ACTIVE" },
          { openstack_id = "openstack-network-gra11", region = "GRA11", status = "ACTIVE" },
          { openstack_id = "openstack-network-par", region = "EU-WEST-PAR", status = "ACTIVE" },
        ]
      }]
    }
  }

  mock_data "ovh_cloud_project_network_private_subnets" {
    defaults = {
      subnets = [{
        id           = "subnet-id"
        cidr         = "10.20.0.0/16"
        dhcp_enabled = true
        gateway_ip   = "10.20.0.1"
        ip_pools = [
          { dhcp = true, end = "10.20.0.254", network = "10.20.0.0/16", region = "GRA", start = "10.20.0.10" },
          { dhcp = true, end = "10.20.0.254", network = "10.20.0.0/16", region = "GRA11", start = "10.20.0.10" },
          { dhcp = true, end = "10.20.0.254", network = "10.20.0.0/16", region = "EU-WEST-PAR", start = "10.20.0.10" },
        ]
      }]
    }
  }

  mock_data "ovh_cloud_project_database_certificates" {
    defaults = { ca = "test-ca" }
  }

  mock_resource "ovh_cloud_project_database" {
    defaults = {
      id     = "cluster-id"
      status = "READY"
      endpoints = [{
        component = "postgresql"
        domain    = "db.example.com"
        path      = ""
        port      = 20184
        scheme    = "postgresql"
        ssl       = true
        ssl_mode  = "required"
        uri       = "postgresql://db.example.com:20184"
      }]
    }
  }

  mock_resource "ovh_cloud_project_database_postgresql_user" {
    defaults = {
      id       = "user-id"
      password = "generated-password"
    }
  }

  # The resource reports the topology refreshed before a service update; the data
  # source reports the topology read after it. Secrets must use the latter.
  mock_resource "ovh_cloud_project_database_prometheus" {
    defaults = {
      username = "prometheus"
      password = "prometheus-password"
      targets  = [{ host = "stale-node.example.com", port = 9273 }]
    }
  }

  mock_data "ovh_cloud_project_database_prometheus" {
    defaults = {
      username = "prometheus"
      targets = [
        { host = "node-1.example.com", port = 9273 },
        { host = "node-2.example.com", port = 9273 },
      ]
    }
  }
}

run "accept_listed_options" {
  command = plan
  assert {
    condition     = local.valid_offer && local.selected_offer.disk_min == 80 && local.selected_offer.disk_max == 400 && local.selected_offer.disk_step == 10
    error_message = "The maintained catalogue should accept this offer and expose its exact storage limits."
  }
  assert {
    condition     = ovh_cloud_project_database.postgresql.service_name == "service-name"
    error_message = "project_name should resolve to the matching project's service name."
  }
  assert {
    condition     = ovh_cloud_project_database.postgresql.nodes[0].network_id == "openstack-network-gra" && ovh_cloud_project_database.postgresql.nodes[0].subnet_id == "subnet-id"
    error_message = "The node should use the OpenStack network ID and subnet ID resolved in the database region."
  }
  assert {
    condition     = length(ovh_cloud_project_database.postgresql.backup_regions) == 0
    error_message = "An empty backup_regions input should leave the provider's default unchanged."
  }
  assert {
    condition     = output.postgresql_host == "db.example.com" && output.postgresql_port == 20184
    error_message = "The common PostgreSQL endpoint outputs should expose connection details without a credential URI."
  }
  assert {
    condition     = output.database_names == {}
    error_message = "The common database_names output should be an empty map when no databases are declared."
  }
}

run "normalize_flavor_for_provider" {
  command = plan
  variables {
    flavor = "B3-4"
  }
  assert {
    condition     = ovh_cloud_project_database.postgresql.flavor == "b3-4"
    error_message = "The provider should receive the normalized catalogue flavor."
  }
}

run "resolve_project_by_id" {
  command = plan
  variables {
    project_id   = "project-id"
    project_name = "ignored"
  }
  assert {
    condition     = ovh_cloud_project_database.postgresql.service_name == "service-name"
    error_message = "project_id should take precedence over project_name and resolve the project."
  }
}

run "accept_users_pools_and_secrets" {
  command = plan
  variables {
    databases = { app = "application" }
    users     = { app = { name = "app", database = "app" } }
    connection_pools = {
      app = { name = "app", database = "app", user = "app", mode = "transaction", size = 5 }
    }
  }
  assert {
    condition     = ovh_okms_secret.user["app"].path == "postgresql/test/app" && ovh_okms_secret.pool["app"].path == "postgresql/test/pools/app"
    error_message = "Direct and pool secrets should be planned under their default paths."
  }
  assert {
    condition = (
      ovh_okms_secret.user["app"].metadata.custom_metadata.database == "application" &&
      ovh_okms_secret.pool["app"].metadata.custom_metadata.database == "application"
    )
    error_message = "Direct and pool secret metadata should record the configured PostgreSQL database name, not its Terraform key."
  }
  assert {
    condition = (
      terraform_data.deletion_guard["user-secret/app"].triggers_replace == "postgresql/test/app" &&
      terraform_data.deletion_guard["pool-secret/app"].triggers_replace == "postgresql/test/pools/app" &&
      terraform_data.secret_okms_deletion_guard["user-secret/app"].triggers_replace == jsonencode({ okms_id = var.okms_id, path = "postgresql/test/app" }) &&
      terraform_data.secret_okms_deletion_guard["pool-secret/app"].triggers_replace == jsonencode({ okms_id = var.okms_id, path = "postgresql/test/pools/app" })
    )
    error_message = "Secret deletion guards should track both the OKMS ID and secret path."
  }
  assert {
    condition     = output.database_names == { app = "application" }
    error_message = "The common database_names output should map each configured key to its PostgreSQL database name."
  }
  assert {
    condition     = terraform_data.pool_user["app"].triggers_replace.user == "app" && terraform_data.pool_user["app"].triggers_replace.user_id == "user-id" && terraform_data.pool_user["app"].triggers_replace.password_reset == null
    error_message = "The pool replacement trigger should track its configured user ID and password-reset generation."
  }
  assert {
    condition = toset(keys(terraform_data.deletion_guard)) == toset([
      "admin-secret",
      "database/app",
      "user/app",
      "user-secret/app",
      "pool/app",
      "pool-secret/app",
    ]) && terraform_data.deletion_guard_barrier.input
    error_message = "Every managed child and OKMS secret should have a deletion guard, and the full-destroy barrier should retain protection."
  }
}

run "manage_admin_account_and_secret" {
  command = plan
  assert {
    condition = (
      ovh_cloud_project_database_postgresql_user.admin.name == "avnadmin" &&
      ovh_cloud_project_database_postgresql_user.admin.password_reset == "initial" &&
      ovh_okms_secret.admin.path == "postgresql/test/avnadmin" &&
      output.admin_username == "avnadmin" &&
      output.admin_secret_path == "postgresql/test/avnadmin"
    )
    error_message = "The module should map avnadmin, reset its password once and publish it at postgresql/<name>/avnadmin, like ovh-mysql."
  }
  assert {
    condition = (
      ovh_okms_secret.admin.metadata.custom_metadata.type == "postgresql-admin" &&
      ovh_okms_secret.admin.metadata.custom_metadata.managed_by == "ovh-postgresql" &&
      ovh_okms_secret.admin.metadata.custom_metadata.username == "avnadmin" &&
      ovh_okms_secret.admin.metadata.custom_metadata.service == "test"
    )
    error_message = "The administrator secret metadata should identify the service and account."
  }
  assert {
    condition = (
      terraform_data.deletion_guard["admin-secret"].triggers_replace == "postgresql/test/avnadmin" &&
      terraform_data.secret_okms_deletion_guard["admin-secret"].triggers_replace == jsonencode({ okms_id = var.okms_id, path = "postgresql/test/avnadmin" })
    )
    error_message = "The administrator secret should have path and OKMS deletion guards."
  }
}

run "customise_admin_secret_path_and_rotation" {
  command = plan
  variables {
    admin_secret_path    = "custom/admin"
    admin_password_reset = "rotation-2"
  }
  assert {
    condition = (
      ovh_okms_secret.admin.path == "custom/admin" &&
      ovh_cloud_project_database_postgresql_user.admin.password_reset == "rotation-2"
    )
    error_message = "admin_secret_path and admin_password_reset should reach the secret and the user."
  }
}

run "reject_missing_admin_password" {
  command = plan
  override_resource {
    target = ovh_cloud_project_database_postgresql_user.admin
    values = { id = "admin-id", password = "" }
  }
  expect_failures = [ovh_okms_secret.admin]
}

run "reject_empty_admin_secret_path" {
  command = plan
  variables {
    admin_secret_path = " "
  }
  expect_failures = [var.admin_secret_path]
}

run "reject_user_named_avnadmin" {
  command = plan
  variables {
    databases = { app = "app" }
    users     = { app = { name = "avnadmin", database = "app" } }
  }
  expect_failures = [var.users]
}

run "reject_user_secret_path_colliding_with_admin" {
  command = plan
  variables {
    databases = { app = "app" }
    users     = { app = { name = "app", database = "app", secret_path = "postgresql/test/avnadmin" } }
  }
  expect_failures = [ovh_cloud_project_database.postgresql]
}

run "exercise_deletion_guards_on_allowed_destroy" {
  command = apply
  variables {
    deletion_protection = false
    databases           = { app = "app" }
  }
  assert {
    condition     = terraform_data.deletion_guard["database/app"].input.deletion_protection == false && terraform_data.deletion_guard_barrier.input == false
    error_message = "The database deletion guard should retain the applied protection setting for destroy."
  }
}

run "accept_pool_without_user_restriction" {
  command = plan
  variables {
    databases = { app = "app" }
    connection_pools = {
      app = { name = "app", database = "app", user = null, mode = "transaction", size = 5 }
    }
  }
  assert {
    condition     = terraform_data.pool_user["app"].triggers_replace.user == null && terraform_data.pool_user["app"].triggers_replace.user_id == null && terraform_data.pool_user["app"].triggers_replace.password_reset == null
    error_message = "The pool replacement trigger should track an unrestricted user setting without a password reset."
  }
}

run "track_pool_user_replacement" {
  command = plan
  variables {
    databases = { app = "app" }
    users     = { app = { name = "app", database = "app" } }
    connection_pools = {
      app = { name = "app", database = "app", user = "app", mode = "transaction", size = 5 }
    }
  }
  override_resource {
    target = ovh_cloud_project_database_postgresql_user.user
    values = { id = "replacement-user-id" }
  }
  assert {
    condition     = terraform_data.pool_user["app"].triggers_replace.user_id == "replacement-user-id"
    error_message = "Replacing a managed PostgreSQL user should change the pool replacement trigger."
  }
}

run "track_pool_user_password_reset" {
  command = plan
  variables {
    databases = { app = "app" }
    users = {
      app = { name = "app", database = "app", password_reset = "rotation-2" }
    }
    connection_pools = {
      app = { name = "app", database = "app", user = "app", mode = "transaction", size = 5 }
    }
  }
  assert {
    condition     = terraform_data.pool_user["app"].triggers_replace.password_reset == "rotation-2"
    error_message = "A restricted pool replacement trigger should track its user's password-reset generation."
  }
}

run "accept_published_regional_alias" {
  command = plan
  variables {
    region = "EU-WEST-PAR"
  }
  assert {
    condition     = local.valid_offer && ovh_cloud_project_database.postgresql.nodes[0].network_id == "openstack-network-par"
    error_message = "The regional alias should appear in the maintained offer catalogue."
  }
}

run "resolve_network_in_distinct_openstack_region" {
  command = plan
  variables {
    network_region = "GRA11"
  }
  assert {
    condition     = ovh_cloud_project_database.postgresql.nodes[0].region == "GRA" && ovh_cloud_project_database.postgresql.nodes[0].network_id == "openstack-network-gra11" && ovh_cloud_project_database.postgresql.nodes[0].subnet_id == "subnet-id"
    error_message = "Network lookup should use its OpenStack region while the node keeps the Managed Database region."
  }
}

run "allow_global_ip_restriction_with_opt_in" {
  command = plan
  variables {
    allow_public_access = true
    ip_restrictions     = [{ ip = "0:0:0:0:0:0:0:0/0" }]
  }
  assert {
    condition     = var.allow_public_access && local.ip_restrictions[0].ip == "0:0:0:0:0:0:0:0/0"
    error_message = "Explicit all-address opt-in should retain the equivalent zero-prefix CIDR."
  }
}

run "reject_unknown_project" {
  command = plan
  variables {
    project_name = "missing-project"
  }
  expect_failures = [ovh_cloud_project_database.postgresql]
  assert {
    condition     = local.service_name == null
    error_message = "An unmatched project_name must not resolve a project."
  }
}

run "reject_unknown_network" {
  command = plan
  variables {
    network_name = "missing"
  }
  expect_failures = [ovh_cloud_project_database.postgresql]
}

run "reject_subnet_outside_network_region" {
  command = plan
  variables {
    network_region = "SBG5"
  }
  expect_failures = [ovh_cloud_project_database.postgresql]
}

run "reject_unknown_subnet" {
  command = plan
  variables {
    subnet_cidr = "10.30.0.0/16"
  }
  expect_failures = [ovh_cloud_project_database.postgresql]
}

run "reject_missing_user_password" {
  command = plan
  variables {
    databases = { app = "app" }
    users     = { app = { name = "app", database = "app" } }
  }
  override_resource {
    target = ovh_cloud_project_database_postgresql_user.user
    values = { id = "user-id", password = "" }
  }
  expect_failures = [ovh_okms_secret.user["app"]]
}

run "reject_invalid_cidr" {
  command = plan
  variables {
    subnet_cidr = "not-a-cidr"
  }
  expect_failures = [var.subnet_cidr]
}

run "reject_invalid_plan" {
  command = plan
  variables {
    plan = "small"
  }
  expect_failures = [var.plan]
}

run "reject_unlisted_engine_version" {
  command = plan
  variables {
    engine_version = "20"
  }
  expect_failures = [var.engine_version]
}

run "reject_unlisted_region" {
  command = plan
  variables {
    region = "UNKNOWN"
  }
  expect_failures = [var.region]
}

run "accept_essential_plan_with_db1_flavor" {
  command = plan
  variables {
    plan      = "essential"
    flavor    = "db1-4"
    disk_size = 80
  }
  assert {
    condition     = local.valid_offer && local.node_count == 1
    error_message = "essential with db1-4 and 80 GB should be accepted as a one-node offer."
  }
}

run "accept_postgresql_19" {
  command = plan
  variables {
    engine_version      = "19"
    required_extensions = ["pgvector"]
  }
  assert {
    condition     = local.valid_offer
    error_message = "PostgreSQL 19 is in the maintained catalogue and should be accepted."
  }
}

run "reject_db1_flavor_on_discovery_plan" {
  command = plan
  variables {
    plan   = "discovery"
    flavor = "db1-4"
  }
  expect_failures = [var.flavor]
}

run "reject_essential_disk_above_maximum" {
  command = plan
  variables {
    plan      = "essential"
    flavor    = "db1-4"
    disk_size = 250
  }
  expect_failures = [ovh_cloud_project_database.postgresql]
}

run "reject_unlisted_flavor" {
  command = plan
  variables {
    flavor = "B3-999"
  }
  expect_failures = [var.flavor]
}

run "reject_fractional_disk_size" {
  command = plan
  variables {
    disk_size = 80.5
  }
  expect_failures = [var.disk_size]
}

run "reject_non_positive_disk_size" {
  command = plan
  variables {
    disk_size = 0
  }
  expect_failures = [var.disk_size]
}

run "reject_disk_below_offer_minimum" {
  command = plan
  variables {
    disk_size = 70
  }
  expect_failures = [ovh_cloud_project_database.postgresql]
  assert {
    condition     = !local.valid_offer
    error_message = "The catalogue must reject disk sizes below the selected offer minimum."
  }
}

run "reject_disk_off_step" {
  command = plan
  variables {
    disk_size = 85
  }
  expect_failures = [ovh_cloud_project_database.postgresql]
  assert {
    condition     = !local.valid_offer
    error_message = "The catalogue must reject disk sizes that do not match the selected offer increment."
  }
}

run "reject_flavor_not_offered_for_plan" {
  command = plan
  variables {
    flavor    = "b3-64"
    disk_size = 1280
  }
  expect_failures = [var.flavor]
}

run "reject_invalid_backup_time" {
  command = plan
  variables {
    backup_time = "25:00:00"
  }
  expect_failures = [var.backup_time]
}

run "reject_duplicate_backup_regions" {
  command = plan
  variables {
    backup_regions = ["GRA", "GRA"]
  }
  expect_failures = [var.backup_regions]
}

run "reject_invalid_user_role" {
  command = plan
  variables {
    databases = { app = "app" }
    users     = { app = { name = "app", database = "app", roles = ["superuser"] } }
  }
  expect_failures = [var.users]
}

run "reject_invalid_pool_mode" {
  command = plan
  variables {
    databases = { app = "app" }
    connection_pools = {
      app = { name = "app", database = "app", mode = "invalid", size = 1 }
    }
  }
  expect_failures = [var.connection_pools]
}

run "reject_non_positive_pool_size" {
  command = plan
  variables {
    databases = { app = "app" }
    connection_pools = {
      app = { name = "app", database = "app", mode = "session", size = 0 }
    }
  }
  expect_failures = [var.connection_pools]
}

run "reject_duplicate_database_names" {
  command = plan
  variables {
    databases = { app = "same", other = "same" }
  }
  expect_failures = [var.databases]
}

run "reject_backup_regions_without_database_region" {
  command = plan
  variables {
    backup_regions = ["SBG"]
  }
  expect_failures = [ovh_cloud_project_database.postgresql]
}

run "reject_equivalent_ipv6_global_ip_restriction_without_opt_in" {
  command = plan
  variables {
    ip_restrictions = [{ ip = "0:0:0:0:0:0:0:0/0" }]
  }
  expect_failures = [var.ip_restrictions]
}

run "reject_global_ip_restriction_without_opt_in" {
  command = plan
  variables {
    ip_restrictions = [{ ip = "0.0.0.0/0" }]
  }
  expect_failures = [var.ip_restrictions]
}

run "reject_duplicate_user_and_pool_secret_paths" {
  command = plan
  variables {
    databases = { app = "app" }
    users     = { app = { name = "app", database = "app", secret_path = "shared" } }
    connection_pools = {
      app = { name = "app", database = "app", user = "app", mode = "session", size = 1, secret_path = "shared" }
    }
  }
  expect_failures = [ovh_cloud_project_database.postgresql]
}

run "reject_user_referencing_undeclared_database" {
  command = plan
  variables {
    databases = { app = "app" }
    users     = { app = { name = "app", database = "missing" } }
  }
  expect_failures = [ovh_cloud_project_database.postgresql]
}

run "reject_pool_referencing_undeclared_database" {
  command = plan
  variables {
    databases = { app = "app" }
    connection_pools = {
      app = { name = "app", database = "missing", mode = "session", size = 1 }
    }
  }
  expect_failures = [ovh_cloud_project_database.postgresql]
}

run "reject_pool_referencing_undeclared_user" {
  command = plan
  variables {
    databases = { app = "app" }
    connection_pools = {
      app = { name = "app", database = "app", user = "missing", mode = "session", size = 1 }
    }
  }
  expect_failures = [ovh_cloud_project_database.postgresql]
}

run "reject_unsupported_extension" {
  command = plan
  variables {
    required_extensions = ["not_an_extension"]
  }
  expect_failures = [ovh_cloud_project_database.postgresql]
}

run "reject_extension_unsupported_for_engine_version" {
  command = plan
  variables {
    required_extensions = ["timescaledb"]
  }
  expect_failures = [ovh_cloud_project_database.postgresql]
}

run "reject_missing_project_selector" {
  command = plan
  variables {
    project_name = null
  }
  expect_failures = [var.project_name]
}

run "reject_disabling_deletion_protection_outside_discovery" {
  command = plan
  variables {
    plan                = "production"
    flavor              = "b3-8"
    disk_size           = 160
    deletion_protection = false
  }
  expect_failures = [check.deletion_protection]
}

run "accept_disabling_deletion_protection_on_essential" {
  command = plan
  variables {
    plan                = "essential"
    flavor              = "db1-4"
    disk_size           = 80
    deletion_protection = false
  }
}

run "prometheus_disabled_by_default" {
  command = plan
  assert {
    condition = (
      length(ovh_cloud_project_database_prometheus.prometheus) == 0 &&
      length(ovh_okms_secret.prometheus) == 0 &&
      output.prometheus_enabled == false &&
      output.prometheus_targets == [] &&
      output.prometheus_secret_path == null
    )
    error_message = "Monitoring should be disabled by default and create no endpoint or secret."
  }
}

run "prometheus_enabled_publishes_credentials" {
  # apply: the targets data source is read after the service is created.
  command = apply
  variables {
    deletion_protection = false
    prometheus          = { enabled = true }
  }
  assert {
    condition = (
      ovh_cloud_project_database_prometheus.prometheus[0].engine == "postgresql" &&
      ovh_cloud_project_database_prometheus.prometheus[0].password_reset == "initial" &&
      ovh_okms_secret.prometheus[0].path == "postgresql/test/monitoring/prometheus" &&
      output.prometheus_secret_path == "postgresql/test/monitoring/prometheus"
    )
    error_message = "Enabling monitoring should create the endpoint and publish its secret at the default path."
  }
  assert {
    condition = jsondecode(ovh_okms_secret.prometheus[0].version.data) == {
      url      = "https://node-1.example.com:9273/metrics"
      urls     = "https://node-1.example.com:9273/metrics,https://node-2.example.com:9273/metrics"
      username = "prometheus"
      password = "prometheus-password"
    }
    error_message = "The Prometheus secret should contain url, urls, username and password."
  }
  assert {
    condition     = output.prometheus_targets == [{ host = "node-1.example.com", port = 9273 }, { host = "node-2.example.com", port = 9273 }]
    error_message = "prometheus_targets should expose every node target read after the service update, without credentials."
  }
  assert {
    condition = (
      ovh_okms_secret.prometheus[0].metadata.custom_metadata.type == "postgresql-prometheus" &&
      ovh_okms_secret.prometheus[0].metadata.custom_metadata.owner == "firestartr"
    )
    error_message = "The Prometheus secret metadata should identify its type and keep secret_custom_metadata."
  }
  assert {
    condition     = !contains(keys(terraform_data.deletion_guard), "prometheus-secret")
    error_message = "The Prometheus secret must stay outside the deletion guards so monitoring can be disabled."
  }
}

run "prometheus_targets_sorted_by_url" {
  # The API may return nodes in any order; the module must publish them sorted.
  command = apply
  variables {
    deletion_protection = false
    prometheus          = { enabled = true }
  }
  override_data {
    target = data.ovh_cloud_project_database_prometheus.prometheus
    values = {
      username = "prometheus"
      targets = [
        { host = "node-2.example.com", port = 9273 },
        { host = "node-1.example.com", port = 9273 },
      ]
    }
  }
  assert {
    condition = (
      output.prometheus_targets == [{ host = "node-1.example.com", port = 9273 }, { host = "node-2.example.com", port = 9273 }] &&
      jsondecode(ovh_okms_secret.prometheus[0].version.data).url == "https://node-1.example.com:9273/metrics" &&
      jsondecode(ovh_okms_secret.prometheus[0].version.data).urls == "https://node-1.example.com:9273/metrics,https://node-2.example.com:9273/metrics"
    )
    error_message = "Prometheus targets, url and urls should be sorted by URL regardless of the API order."
  }
}

run "prometheus_custom_path_and_rotation" {
  command = plan
  variables {
    prometheus = {
      enabled        = true
      password_reset = "rotation-2"
      secret_path    = "custom/prometheus"
    }
  }
  assert {
    condition = (
      ovh_okms_secret.prometheus[0].path == "custom/prometheus" &&
      ovh_cloud_project_database_prometheus.prometheus[0].password_reset == "rotation-2" &&
      terraform_data.prometheus_password_reset[0].input == "rotation-2"
    )
    error_message = "prometheus.secret_path and prometheus.password_reset should reach the secret, the endpoint and its replacement trigger."
  }
}

run "reject_prometheus_path_colliding_with_user" {
  command = plan
  variables {
    databases  = { app = "app" }
    users      = { app = { name = "app", database = "app" } }
    prometheus = { enabled = true, secret_path = "postgresql/test/app" }
  }
  expect_failures = [ovh_cloud_project_database.postgresql]
}

run "reject_missing_prometheus_password" {
  command = plan
  variables {
    prometheus = { enabled = true }
  }
  override_resource {
    target = ovh_cloud_project_database_prometheus.prometheus
    values = { password = "" }
  }
  expect_failures = [ovh_okms_secret.prometheus[0]]
}

run "reject_empty_prometheus_secret_path" {
  command = plan
  variables {
    prometheus = { enabled = true, secret_path = " " }
  }
  expect_failures = [var.prometheus]
}
