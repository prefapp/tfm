# OpenTofu-only: Terraform cannot mock the nested set returned by ovh_cloud_projects,
# so these runs resolve the project and plan the Prometheus resources under OpenTofu.

# Valid baseline: every run plans successfully unless it overrides one input.
variables {
  project_id          = "project-id"
  okms_id             = "kms-id"
  name                = "test-mysql"
  region              = "GRA"
  engine_version      = "8.4"
  plan                = "discovery"
  flavor              = "b3-4"
  use_private_network = false
  ip_restrictions     = [{ ip = "192.0.2.1/32", description = "Test client" }]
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

  mock_data "ovh_cloud_project_database_capabilities" {
    defaults = {
      engines = [{
        name            = "mysql"
        versions        = ["8.4"]
        default_version = "8.4"
        description     = "MySQL"
        ssl_modes       = ["REQUIRED"]
      }]
      plans = [
        { name = "discovery", description = "Discovery", backup_retention = "2d" },
        { name = "production", description = "Production", backup_retention = "14d" },
      ]
      flavors = [{ name = "b3-4", core = 2, memory = 4, storage = 40 }]
      options = []
    }
  }

  mock_resource "ovh_cloud_project_database" {
    defaults = {
      id     = "cluster-id"
      status = "READY"
      endpoints = [{
        component = "mysql"
        domain    = "db.example.com"
        path      = ""
        port      = 20184
        scheme    = "mysql"
        ssl       = true
        ssl_mode  = "REQUIRED"
        uri       = "mysql://db.example.com:20184"
      }]
    }
  }

  mock_resource "ovh_cloud_project_database_user" {
    defaults = {
      id       = "admin-id"
      password = "admin-password"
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
      ovh_cloud_project_database_prometheus.prometheus[0].engine == "mysql" &&
      ovh_cloud_project_database_prometheus.prometheus[0].password_reset == "initial" &&
      ovh_okms_secret.prometheus[0].path == "mysql/test-mysql/monitoring/prometheus" &&
      output.prometheus_secret_path == "mysql/test-mysql/monitoring/prometheus"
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
    condition     = ovh_okms_secret.prometheus[0].metadata.custom_metadata.type == "mysql-prometheus"
    error_message = "The Prometheus secret metadata should identify its type."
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

run "reject_prometheus_path_colliding_with_admin" {
  command = plan
  variables {
    prometheus = { enabled = true, secret_path = "mysql/test-mysql/avnadmin" }
  }

  expect_failures = [ovh_okms_secret.prometheus[0]]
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
