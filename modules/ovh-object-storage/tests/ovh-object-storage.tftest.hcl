mock_provider "ovh" {
  alias = "mock"

  mock_data "ovh_cloud_projects" {
    defaults = {
      projects = [{
        service_name  = "svc-1"
        project_id    = "project-id"
        project_name  = "test-project"
        description   = "test-project"
        status        = "ok"
        access        = "full"
        creation_date = "2024-01-01"
        expiration    = "2099-01-01"
        iam           = { display_name = "test", id = "iam-id", urn = "urn:test", tags = {} }
        manual_quota  = false
        order_id      = 1
        plan_code     = "project.2018"
        unleash       = false
      }]
    }
  }
}

variables {
  project_name = "test-project"
  okms_id      = "kms-id"
  buckets = {
    "example-remote" = {
      region     = "GRA"
      versioning = true
      lifecycle_rules = [{
        id                          = "config"
        filter                      = { prefix = "app/config/" }
        noncurrent_expiration_days  = 1
        noncurrent_versions_to_keep = 3
      }]
    }
    "example-vault-data" = { region = "GRA" }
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

run "plans_buckets_users_and_secrets" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  assert {
    condition     = length(ovh_cloud_storage_object_bucket.bucket) == 2
    error_message = "Expected two buckets."
  }

  assert {
    condition     = length(ovh_cloud_storage_object_bucket_lifecycle.lifecycle) == 1
    error_message = "Only the bucket with lifecycle rules should get a lifecycle configuration."
  }

  assert {
    condition     = length(ovh_okms_secret.credential) == 2
    error_message = "Expected one OKMS secret per user."
  }

  assert {
    condition     = jsondecode(ovh_cloud_project_user_s3_policy.policy["vault"].policy).Statement[1].Resource[0] == "arn:aws:s3:::example-vault-data/vault/*"
    error_message = "The prefix must restrict the object resource."
  }

  assert {
    condition     = !contains(jsondecode(ovh_cloud_project_user_s3_policy.policy["example-service"].policy).Statement[1].Action, "s3:PutObject")
    error_message = "read access must not allow writes."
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

  expect_failures = [var.users]
}

run "reject_mixed_region_user" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    buckets = {
      bucket-a = { region = "GRA" }
      bucket-b = { region = "EU-WEST-PAR" }
    }
    users = { u = { buckets = { bucket-a = { access = "read" }, bucket-b = { access = "read" } } } }
  }

  expect_failures = [ovh_cloud_project_user.user["u"]]
}

run "reject_invalid_access" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    users = { u = { buckets = { "example-vault-data" = { access = "admin" } } } }
  }

  expect_failures = [var.users]
}
