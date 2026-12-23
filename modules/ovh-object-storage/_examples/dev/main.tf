module "ovh_object_storage" {
  source = "../../"

  project_name = "example-project"
  okms_id      = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"

  buckets = {
    "example-remote" = {
      region     = "GRA"
      versioning = "ENABLED"
      lifecycle_rules = [{
        id                          = "config-noncurrent"
        filter                      = { prefix = "config/" }
        noncurrent_expiration_days  = 1
        noncurrent_versions_to_keep = 3
      }]
    }
    "example-data" = {
      region                  = "GRA"
      service_accounts_create = true
      extra_users             = { "user-AbCd1234" = "ro" }
    }
  }

  users = {
    app = {
      description = "Application with read/write access to one prefix"
      buckets = {
        "example-data" = { access = "readwritedelete", prefix = "app" }
      }
    }
    reader = {
      buckets = {
        "example-remote" = { access = "read" }
        "example-data"   = { access = "read" }
      }
    }
  }
}

output "secret_paths" {
  description = "OKMS paths to deliver to workloads (for example with External Secrets Operator)."
  value       = module.ovh_object_storage.secret_paths
}
