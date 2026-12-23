# OpenTofu runs this file instead of the .tftest.hcl one with the same name: it resolves the project through a mocked
# ovh_cloud_projects, which Terraform cannot mock (nested set). Terraform runs the validation-only subset.

mock_provider "ovh" {
  alias = "mock"

  mock_data "ovh_cloud_projects" {
    defaults = {
      projects = [
        {
          project_id    = "test-project"
          service_name  = "test-service-name"
          project_name  = "example-project"
          description   = "Example project"
          access        = "full"
          creation_date = "2026-01-01T00:00:00Z"
          expiration    = ""
          iam           = { display_name = "example", id = "iam-1", tags = { env = "test" }, urn = "urn:v1:eu:resource:publicCloudProject:test-project" }
          manual_quota  = false
          order_id      = 1
          plan_code     = "project.2018"
          status        = "ok"
          unleash       = false
        },
      ]
    }
  }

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

run "plans_service_accounts" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  assert {
    condition = toset(keys(ovh_cloud_project_user.access)) == toset([
      "example-vault-data/sa/ro", "example-vault-data/sa/rw",
    ])
    error_message = "Expected -ro and -rw users for the service accounts only; extra users are not created."
  }

  assert {
    condition     = ovh_cloud_project_user.access["example-vault-data/sa/ro"].description == "example-vault-data-ro"
    error_message = "Unexpected user names."
  }

  assert {
    condition     = alltrue([for u in values(ovh_cloud_project_user.access) : toset(u.role_names) == toset(["objectstore_operator"])])
    error_message = "All users need the objectstore_operator role."
  }

  # OVHcloud rejects policy actions outside its supported list (for example s3:GetObjectVersion).
  assert {
    condition = alltrue([
      for p in concat(values(ovh_cloud_project_user_s3_policy.access), values(ovh_cloud_project_user_s3_policy.extra)) :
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
    ])
    error_message = "Expected one OKMS secret per ro and rw user, so each can get its own OKMS permissions."
  }
}

run "secrets_do_not_publish_openstack_login" {
  command = apply
  providers = {
    ovh = ovh.mock
  }

  variables {
    deletion_protection = false # the test destroys what it applies
  }

  # Username and password allow signing in to OpenStack and doing more than S3; they must not be published.
  assert {
    condition = alltrue([
      for s in values(ovh_okms_secret.access) :
      !anytrue([for k in ["username", "password", "user_id"] : contains(keys(jsondecode(s.version.data)), k)])
    ])
    error_message = "Secrets must not contain the OpenStack username, password or user id."
  }

  assert {
    condition = alltrue([
      for s in values(ovh_okms_secret.access) :
      alltrue([for k in ["access_key_id", "secret_access_key", "bucket", "region", "endpoint"] : contains(keys(jsondecode(s.version.data)), k)])
    ])
    error_message = "Secrets must keep the S3 access keys, bucket, region and endpoint."
  }
}

run "extra_users_get_one_policy_and_no_secret" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    buckets = {
      "example-remote"     = { region = "GRA", extra_users = { "user-existing" = "ro" } }
      "example-vault-data" = { region = "GRA", extra_users = { "user-existing" = "rw" } }
    }
    users = {}
  }

  assert {
    condition     = keys(ovh_cloud_project_user_s3_policy.extra) == ["user-existing"] && length(ovh_cloud_project_user.access) == 0 && length(ovh_okms_secret.access) == 0
    error_message = "An existing user gets a single policy and no user or secret is created."
  }

  assert {
    condition     = length(jsondecode(ovh_cloud_project_user_s3_policy.extra["user-existing"].policy).Statement) == 4
    error_message = "The policy needs a bucket and an objects statement per bucket."
  }

  assert {
    condition     = length(distinct(jsondecode(ovh_cloud_project_user_s3_policy.extra["user-existing"].policy).Statement[*].Sid)) == 4
    error_message = "Statement ids must be unique."
  }

  assert {
    condition = (
      !contains(jsondecode(ovh_cloud_project_user_s3_policy.extra["user-existing"].policy).Statement[1].Action, "s3:PutObject") &&
      jsondecode(ovh_cloud_project_user_s3_policy.extra["user-existing"].policy).Statement[1].Resource[0] == "arn:aws:s3:::example-remote/*" &&
      contains(jsondecode(ovh_cloud_project_user_s3_policy.extra["user-existing"].policy).Statement[3].Action, "s3:DeleteObject")
    )
    error_message = "ro must be read-only and rw must allow writes and deletes, each on its own bucket."
  }
}

run "reject_extra_user_that_does_not_exist" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    buckets = { example-bucket = { region = "GRA", extra_users = { "user-missing" = "ro" } } }
    users   = {}
  }

  expect_failures = [ovh_cloud_project_user_s3_policy.extra["user-missing"]]
}

run "reject_extra_user_without_objectstore_role" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    buckets = { example-bucket = { region = "GRA", extra_users = { "user-norole" = "rw" } } }
    users   = {}
  }

  expect_failures = [ovh_cloud_project_user_s3_policy.extra["user-norole"]]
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

run "unique_statement_ids_for_similar_bucket_keys" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    buckets = {
      "logs-prod" = { region = "GRA" }
      "logsprod"  = { region = "GRA" }
    }
    users = {
      app = {
        buckets = {
          "logs-prod" = { access = "read" }
          "logsprod"  = { access = "readwrite" }
        }
      }
    }
  }

  assert {
    condition = (
      length(jsondecode(ovh_cloud_project_user_s3_policy.policy["app"].policy).Statement) == 4 &&
      length(distinct(jsondecode(ovh_cloud_project_user_s3_policy.policy["app"].policy).Statement[*].Sid)) == 4
    )
    error_message = "Bucket keys that differ only in punctuation must still get unique statement ids."
  }
}

run "access_users_output_lists_generated_usernames" {
  command = apply
  providers = {
    ovh = ovh.mock
  }

  variables {
    deletion_protection = false # the test destroys what it applies
    buckets             = { "example-data" = { region = "GRA", service_accounts_create = true } }
    users               = {}
  }

  assert {
    condition     = jsonencode(sort(keys(output.access_users))) == "[\"example-data/sa/ro\",\"example-data/sa/rw\"]"
    error_message = "access_users must list one entry per service account."
  }

  assert {
    condition     = output.access_users["example-data/sa/ro"].description == "example-data-ro"
    error_message = "access_users must carry the description."
  }

  assert {
    condition     = can(output.access_users["example-data/sa/ro"].username) && !can(output.access_users["example-data/sa/ro"].password)
    error_message = "access_users exposes the username but never the password."
  }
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

  expect_failures = [var.users]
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

  expect_failures = [var.users]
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

  expect_failures = [var.users]
}

run "accept_prefix_with_trailing_slash" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    buckets = { example-data = { region = "GRA" } }
    users   = { app = { buckets = { example-data = { access = "read", prefix = "app/" } } } }
  }

  assert {
    condition     = jsondecode(ovh_cloud_project_user_s3_policy.policy["app"].policy).Statement[1].Resource[0] == "arn:aws:s3:::example-data/app/*"
    error_message = "A trailing slash must not be doubled."
  }
}

run "project_id_resolves_to_service_name" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  assert {
    condition     = alltrue([for b in ovh_cloud_storage_object_bucket.bucket : b.service_name == "test-service-name"])
    error_message = "project_id must be resolved to the project's service_name."
  }
}

run "project_selected_by_service_name" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    project_id = "test-service-name"
  }

  assert {
    condition     = alltrue([for b in ovh_cloud_storage_object_bucket.bucket : b.service_name == "test-service-name"])
    error_message = "project_id may also be the service_name."
  }
}

run "project_selected_by_name" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    project_id   = null
    project_name = "Example-Project"
  }

  assert {
    condition     = alltrue([for b in ovh_cloud_storage_object_bucket.bucket : b.service_name == "test-service-name"])
    error_message = "project_name is matched case-insensitively against the project name."
  }
}

run "reject_unknown_project_id" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    project_id = "unknown-project"
  }

  expect_failures = [ovh_cloud_storage_object_bucket.bucket, ovh_cloud_project_user.user, ovh_cloud_project_user.access]
}

run "reject_unknown_project_name" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    project_id   = null
    project_name = "unknown-project"
  }

  expect_failures = [ovh_cloud_storage_object_bucket.bucket, ovh_cloud_project_user.user, ovh_cloud_project_user.access]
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

  expect_failures = [var.users]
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

run "suspended_versioning_is_sent_and_allows_noncurrent_rules" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    buckets = {
      example-data = {
        region     = "GRA"
        versioning = "SUSPENDED"
        lifecycle_rules = [{
          id                          = "old-versions"
          noncurrent_expiration_days  = 1
          noncurrent_versions_to_keep = 3
        }]
      }
    }
    users = {}
  }

  assert {
    condition     = ovh_cloud_storage_object_bucket.bucket["example-data"].versioning.status == "SUSPENDED"
    error_message = "SUSPENDED must be passed to the provider, not DISABLED."
  }
}

run "versioning_is_disabled_by_default" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    buckets = { example-data = { region = "GRA" } }
    users   = {}
  }

  assert {
    condition     = ovh_cloud_storage_object_bucket.bucket["example-data"].versioning.status == "DISABLED"
    error_message = "Versioning defaults to DISABLED."
  }
}

run "user_description_goes_to_secret_metadata" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    users = {
      app = {
        description = "Free text"
        buckets     = { "example-remote" = { access = "read" } }
      }
      reader = { buckets = { "example-remote" = { access = "read" } } }
    }
  }

  # OVHcloud cannot update a user's description: sending the free text would rotate the S3 keys on every edit.
  assert {
    condition     = ovh_cloud_project_user.user["app"].description == "S3 user app"
    error_message = "The OVHcloud description must not depend on users[*].description."
  }

  assert {
    condition     = ovh_okms_secret.credential["app"].metadata.custom_metadata["description"] == "Free text"
    error_message = "users[*].description must be stored in the secret metadata."
  }

  assert {
    condition     = !contains(keys(ovh_okms_secret.credential["reader"].metadata.custom_metadata), "description")
    error_message = "Users without description must not get the metadata key."
  }
}

run "buckets_are_protected_from_deletion_by_default" {
  command = plan

  providers = {
    ovh = ovh.mock
  }

  assert {
    condition     = toset(keys(terraform_data.bucket_deletion_guard)) == toset(keys(var.buckets))
    error_message = "Every bucket must have a deletion guard."
  }

  assert {
    condition     = alltrue([for g in terraform_data.bucket_deletion_guard : g.input.deletion_protection])
    error_message = "deletion_protection must be enabled by default."
  }
}
