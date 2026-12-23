# Terraform cannot mock ovh_cloud_projects, so only the checks that fail at variable validation run here.
# The tofutest file with the same name runs the full suite under OpenTofu.

mock_provider "ovh" {
  alias = "mock"

  mock_data "ovh_cloud_project_users" {
    defaults = {
      users = [
        {
          user_id       = "1"
          creation_date = "2026-01-01T00:00:00Z"
          status        = "ok"
          username      = "user-existing"
          description   = "A person"
          roles         = [{ id = "r1", name = "compute_operator", description = "", permissions = [] }, { id = "r2", name = "objectstore_operator", description = "", permissions = [] }]
        },
        {
          user_id       = "2"
          creation_date = "2026-01-01T00:00:00Z"
          status        = "ok"
          username      = "user-norole"
          description   = "No object storage role"
          roles         = [{ id = "r1", name = "compute_operator", description = "", permissions = [] }]
        },
      ]
    }
  }
}

variables {
  project_id = "test-project"
  okms_id    = "kms-id"
  buckets = {
    "example-remote" = {
      region     = "GRA"
      versioning = "ENABLED"
      lifecycle_rules = [{
        id                          = "config"
        filter                      = { prefix = "app/config/" }
        noncurrent_expiration_days  = 1
        noncurrent_versions_to_keep = 3
      }]
    }
    "example-vault-data" = {
      region                  = "GRA"
      service_accounts_create = true
      extra_users             = { "user-existing" = "rw" }
    }
  }
  users = {
    vault = {
      buckets = { "example-vault-data" = { access = "readwritedelete", prefix = "vault" } }
    }
    example-service = {
      buckets = { "example-remote" = { access = "read" } }
    }
  }
}

run "reject_noncurrent_without_versioning" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    buckets = {
      b = {
        region = "GRA"
        lifecycle_rules = [{
          id                         = "x"
          noncurrent_expiration_days = 1
        }]
      }
    }
    users = {}
  }

  expect_failures = [var.buckets]
}

run "reject_lowercase_region" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    buckets = { b = { region = "gra" } }
    users   = {}
  }

  expect_failures = [var.buckets]
}

run "reject_unknown_bucket_reference" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    users = { u = { buckets = { missing = { access = "read" } } } }
  }

  # Terraform also evaluates the project precondition (the project list cannot be mocked here).
  expect_failures = [var.users, ovh_cloud_storage_object_bucket.bucket, ovh_cloud_project_user.access]
}

run "reject_invalid_access" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    users = { u = { buckets = { "example-vault-data" = { access = "admin" } } } }
  }

  # Terraform also evaluates the project precondition (the project list cannot be mocked here).
  expect_failures = [var.users, ovh_cloud_storage_object_bucket.bucket, ovh_cloud_project_user.access]
}

run "reject_invalid_extra_user" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    buckets = { b = { region = "GRA", extra_users = { "a/b" = "ro" } } }
    users   = {}
  }

  expect_failures = [var.buckets]
}

run "reject_invalid_extra_user_mode" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    buckets = { b = { region = "GRA", extra_users = { "user-existing" = "admin" } } }
    users   = {}
  }

  expect_failures = [var.buckets]
}

run "reject_prefix_that_leaves_user_without_access" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    buckets = { example-data = { region = "GRA" } }
    users   = { app = { buckets = { example-data = { access = "read", prefix = "/" } } } }
  }

  # Terraform also evaluates the project precondition (the project list cannot be mocked here).
  expect_failures = [var.users, ovh_cloud_storage_object_bucket.bucket]
}

run "reject_empty_prefix" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    buckets = { example-data = { region = "GRA" } }
    users   = { app = { buckets = { example-data = { access = "read", prefix = "" } } } }
  }

  # Terraform also evaluates the project precondition (the project list cannot be mocked here).
  expect_failures = [var.users, ovh_cloud_storage_object_bucket.bucket]
}

run "reject_prefix_with_leading_slash_or_wildcard" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    buckets = { example-data = { region = "GRA" } }
    users   = { app = { buckets = { example-data = { access = "read", prefix = "/app" } } } }
  }

  # Terraform also evaluates the project precondition (the project list cannot be mocked here).
  expect_failures = [var.users, ovh_cloud_storage_object_bucket.bucket]
}

run "reject_user_key_that_could_collide_with_service_account_path" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    buckets = { example-logs = { region = "GRA", service_accounts_create = true } }
    users   = { "example-logs/sa/ro" = { buckets = { example-logs = { access = "read" } } } }
  }

  # Terraform also evaluates the project precondition (the project list cannot be mocked here).
  expect_failures = [var.users, ovh_cloud_storage_object_bucket.bucket, ovh_cloud_project_user.access]
}

run "reject_duplicate_bucket_names" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    buckets = {
      first  = { name = "example-shared", region = "GRA" }
      second = { name = "example-shared", region = "GRA" }
    }
    users = {}
  }

  expect_failures = [var.buckets]
}

run "reject_zero_lifecycle_values" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    buckets = {
      example-data = {
        region     = "GRA"
        versioning = "ENABLED"
        lifecycle_rules = [{
          id                          = "bad"
          noncurrent_expiration_days  = 1
          noncurrent_versions_to_keep = 0
        }]
      }
    }
    users = {}
  }

  expect_failures = [var.buckets]
}

run "reject_invalid_versioning_status" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    buckets = { example-data = { region = "GRA", versioning = "true" } }
    users   = {}
  }

  expect_failures = [var.buckets]
}
