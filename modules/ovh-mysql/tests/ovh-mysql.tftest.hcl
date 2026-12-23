mock_provider "ovh" {
  alias = "mock"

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
        { name = "essential", description = "Essential", backup_retention = "2d" },
        { name = "discovery", description = "Discovery", backup_retention = "2d" },
        { name = "production", description = "Production", backup_retention = "14d" },
        { name = "advanced", description = "Advanced", backup_retention = "30d" },
      ]
      flavors = [{ name = "b3-4", core = 2, memory = 4, storage = 40 }]
      options = []
    }
  }
}

run "accept_essential_plan" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    project_id          = "project-id"
    okms_id             = "kms-id"
    name                = "test-mysql"
    region              = "GRA"
    engine_version      = "8.4"
    plan                = "essential"
    flavor              = "db1-4"
    use_private_network = false
    ip_restrictions     = [{ ip = "192.0.2.1/32", description = "Test client" }]
  }

  # The mocked provider returns no project, so only the project lookup fails: var.plan accepts "essential".
  expect_failures = [data.ovh_cloud_project_database_capabilities.capabilities]
}

run "reject_invalid_plan" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    project_id          = "project-id"
    okms_id             = "kms-id"
    name                = "test-mysql"
    region              = "GRA"
    engine_version      = "8.4"
    plan                = "tiny"
    flavor              = "b3-4"
    use_private_network = false
    ip_restrictions     = [{ ip = "192.0.2.1/32", description = "Test client" }]
  }

  expect_failures = [var.plan, data.ovh_cloud_project_database_capabilities.capabilities]
}

run "reject_invalid_backup_time" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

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
    backup_time         = "25:00:00"
  }

  expect_failures = [var.backup_time, data.ovh_cloud_project_database_capabilities.capabilities]
}

run "reject_duplicate_database_names" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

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
    databases           = ["app", "app"]
  }

  expect_failures = [var.databases, data.ovh_cloud_project_database_capabilities.capabilities]
}

run "reject_public_cidr_without_opt_in" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    project_id          = "project-id"
    okms_id             = "kms-id"
    name                = "test-mysql"
    region              = "GRA"
    engine_version      = "8.4"
    plan                = "discovery"
    flavor              = "b3-4"
    use_private_network = false
    ip_restrictions = [{
      ip          = "0.0.0.0/0"
      description = "Public access"
    }]
  }

  expect_failures = [var.ip_restrictions, data.ovh_cloud_project_database_capabilities.capabilities]
}

run "reject_equivalent_unrestricted_ipv6_cidr_without_opt_in" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    project_id          = "project-id"
    okms_id             = "kms-id"
    name                = "test-mysql"
    region              = "GRA"
    engine_version      = "8.4"
    plan                = "discovery"
    flavor              = "b3-4"
    use_private_network = false
    ip_restrictions = [{
      ip          = "0:0:0:0:0:0:0:0/0"
      description = "Unrestricted IPv6"
    }]
  }

  expect_failures = [var.ip_restrictions, data.ovh_cloud_project_database_capabilities.capabilities]
}

run "reject_empty_ip_restrictions" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    project_id          = "project-id"
    okms_id             = "kms-id"
    name                = "test-mysql"
    region              = "GRA"
    engine_version      = "8.4"
    plan                = "discovery"
    flavor              = "b3-4"
    use_private_network = false
    ip_restrictions     = []
  }

  expect_failures = [var.ip_restrictions, data.ovh_cloud_project_database_capabilities.capabilities]
}

run "reject_missing_ip_restrictions_without_private_network" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    project_id          = "project-id"
    okms_id             = "kms-id"
    name                = "test-mysql"
    region              = "GRA"
    engine_version      = "8.4"
    plan                = "discovery"
    flavor              = "b3-4"
    use_private_network = false
  }

  expect_failures = [var.ip_restrictions, data.ovh_cloud_project_database_capabilities.capabilities]
}

run "reject_invalid_cidr" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    project_id          = "project-id"
    okms_id             = "kms-id"
    name                = "test-mysql"
    region              = "GRA"
    engine_version      = "8.4"
    plan                = "discovery"
    flavor              = "b3-4"
    use_private_network = false
    ip_restrictions = [{
      ip          = "not-a-cidr"
      description = "Invalid"
    }]
  }

  expect_failures = [var.ip_restrictions, data.ovh_cloud_project_database_capabilities.capabilities]
}

run "reject_invalid_backup_region_count" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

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
    backup_regions      = ["GRA", "SBG", "BHS"]
  }

  expect_failures = [var.backup_regions, data.ovh_cloud_project_database_capabilities.capabilities]
}

run "reject_empty_admin_secret_path" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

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
    admin_secret_path   = " "
  }

  expect_failures = [var.admin_secret_path, data.ovh_cloud_project_database_capabilities.capabilities]
}

run "reject_empty_network_region" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    project_id          = "project-id"
    okms_id             = "kms-id"
    name                = "test-mysql"
    region              = "GRA"
    network_region      = " "
    engine_version      = "8.4"
    plan                = "discovery"
    flavor              = "b3-4"
    use_private_network = false
    ip_restrictions     = [{ ip = "192.0.2.1/32", description = "Test client" }]
  }

  expect_failures = [var.network_region, data.ovh_cloud_project_database_capabilities.capabilities]
}

run "reject_empty_prometheus_secret_path" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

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
    prometheus          = { enabled = true, secret_path = " " }
  }

  expect_failures = [var.prometheus, data.ovh_cloud_project_database_capabilities.capabilities]
}
