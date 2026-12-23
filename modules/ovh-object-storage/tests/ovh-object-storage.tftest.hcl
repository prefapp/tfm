mock_provider "ovh" {
  alias = "mock"
}

variables {
  project_id = "test-project"
  okms_id    = "kms-id"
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
    "example-vault-data" = {
      region                  = "GRA"
      service_accounts_create = true
      extra_users             = ["jane-doe"]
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

run "plans_service_accounts_and_extra_users" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  assert {
    condition = toset(keys(ovh_cloud_project_user.access)) == toset([
      "example-vault-data/sa/ro", "example-vault-data/sa/rw",
      "example-vault-data/auth/jane-doe/ro", "example-vault-data/auth/jane-doe/rw",
    ])
    error_message = "Expected -ro and -rw users for the service accounts and for each extra user account."
  }

  assert {
    condition     = ovh_cloud_project_user.access["example-vault-data/auth/jane-doe/rw"].description == "test-project-auth-jane-doe-example-vault-data-rw" && ovh_cloud_project_user.access["example-vault-data/sa/ro"].description == "example-vault-data-ro"
    error_message = "Unexpected user names."
  }

  assert {
    condition     = alltrue([for u in values(ovh_cloud_project_user.access) : toset(u.role_names) == toset(["objectstore_operator"])])
    error_message = "All users need the objectstore_operator role."
  }

  # OVHcloud rejects policy actions outside its supported list (for example s3:GetObjectVersion).
  assert {
    condition = alltrue([
      for p in values(ovh_cloud_project_user_s3_policy.access) :
      !anytrue([for a in flatten(jsondecode(p.policy).Statement[*].Action) : contains(["s3:GetObjectVersion", "s3:DeleteObjectVersion"], a)])
    ])
    error_message = "Policies must not use actions that the OVHcloud API does not accept."
  }

  assert {
    condition     = !contains(jsondecode(ovh_cloud_project_user_s3_policy.access["example-vault-data/sa/ro"].policy).Statement[1].Action, "s3:PutObject") && contains(jsondecode(ovh_cloud_project_user_s3_policy.access["example-vault-data/sa/rw"].policy).Statement[1].Action, "s3:PutObject")
    error_message = "-ro must not allow writes and -rw must."
  }

  assert {
    condition     = !anytrue([for s in values(ovh_okms_secret.access) : s.metadata.cas_required]) && !anytrue([for s in values(ovh_okms_secret.credential) : s.metadata.cas_required])
    error_message = "OKMS secrets must not require check-and-set: OVHcloud then rejects every update that does not pass cas."
  }

  assert {
    condition     = toset(keys(ovh_cloud_project_user_s3_policy.access)) == toset(keys(ovh_cloud_project_user.access)) && toset(keys(ovh_cloud_project_user_s3_credential.access)) == toset(keys(ovh_cloud_project_user.access))
    error_message = "Every user needs an S3 credential and an S3 policy; without the policy the credential cannot do anything."
  }

  assert {
    condition = toset(values(ovh_okms_secret.access)[*].path) == toset([
      "object-storage/example-vault-data/sa/ro", "object-storage/example-vault-data/sa/rw",
      "object-storage/example-vault-data/auth/jane-doe/ro", "object-storage/example-vault-data/auth/jane-doe/rw",
    ])
    error_message = "Expected one OKMS secret per ro and rw user, so each can get its own OKMS permissions."
  }
}

run "no_accounts_by_default" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    buckets = { bucket-b = { region = "GRA" } }
    users   = {}
  }

  assert {
    condition     = length(ovh_cloud_project_user.access) == 0 && length(ovh_okms_secret.access) == 0
    error_message = "No service accounts or extra users unless requested."
  }
}

run "reject_invalid_extra_user" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    buckets = { b = { region = "GRA", extra_users = ["a/b"] } }
    users   = {}
  }

  expect_failures = [var.buckets]
}
