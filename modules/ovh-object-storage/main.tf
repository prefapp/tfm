resource "ovh_cloud_project_user" "user" {
  for_each = var.users

  service_name = local.resource_service_name
  # Fixed label: OVHcloud cannot update a user's description, so any change replaces the user and its S3 keys.
  # users[*].description is stored in the metadata of the OKMS secret instead.
  description = "S3 user ${each.key}"
  role_names  = ["objectstore_operator"]

  lifecycle {
    precondition {
      condition     = local.service_name != null
      error_message = "Could not find exactly one OVHcloud Public Cloud project. Check project_id or project_name; project_id takes precedence."
    }

    precondition {
      condition     = length(local.user_regions[each.key]) == 1
      error_message = "All buckets of one user must be in the same region, so a single endpoint can be published."
    }
  }
}

resource "ovh_cloud_storage_object_bucket" "bucket" {
  for_each = var.buckets

  service_name = local.resource_service_name
  name         = local.bucket_names[each.key]
  region       = each.value.region
  tags         = each.value.tags

  encryption = {
    algorithm = each.value.encryption
  }

  versioning = {
    status = each.value.versioning
  }

  lifecycle {
    precondition {
      condition     = local.service_name != null
      error_message = "Could not find exactly one OVHcloud Public Cloud project. Check project_id or project_name; project_id takes precedence."
    }
  }
}

# Depends on the bucket and on everything attached to it, so it is destroyed first and stops the apply before the
# bucket, its lifecycle rules or its credentials are touched.
resource "terraform_data" "bucket_deletion_guard" {
  for_each = ovh_cloud_storage_object_bucket.bucket

  depends_on = [
    ovh_cloud_storage_object_bucket_lifecycle.lifecycle,
    ovh_cloud_project_user_s3_policy.extra,
    ovh_okms_secret.access,
    ovh_okms_secret.credential,
  ]

  # The arguments that make the provider replace the bucket.
  triggers_replace = "${each.value.service_name}/${each.value.region}/${each.value.name}"
  input = {
    deletion_protection = var.deletion_protection
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      if [ "${self.input.deletion_protection}" = "true" ]; then
        printf '%s\n' 'Refusing to delete an Object Storage bucket because deletion_protection is enabled.' >&2
        exit 1
      fi
    EOT
  }
}

resource "ovh_cloud_storage_object_bucket_lifecycle" "lifecycle" {
  for_each = local.buckets_with_lifecycle

  service_name = local.resource_service_name
  bucket_id    = ovh_cloud_storage_object_bucket.bucket[each.key].id

  rules = [
    for r in each.value.lifecycle_rules : {
      id     = r.id
      status = r.status
      filter = r.filter == null ? null : {
        prefix = r.filter.prefix
        tags   = r.filter.tags
      }
      expiration = (r.expiration_days == null && r.expired_object_delete_marker_only == null) ? null : {
        days                         = r.expiration_days
        expired_object_delete_marker = r.expired_object_delete_marker_only
      }
      noncurrent_version_expiration = r.noncurrent_expiration_days == null ? null : {
        noncurrent_days           = r.noncurrent_expiration_days
        newer_noncurrent_versions = r.noncurrent_versions_to_keep
      }
      abort_incomplete_multipart_upload = r.abort_incomplete_multipart_days == null ? null : {
        days_after_initiation = r.abort_incomplete_multipart_days
      }
    }
  ]
}

resource "ovh_cloud_project_user_s3_credential" "credential" {
  for_each = var.users

  service_name = local.resource_service_name
  user_id      = ovh_cloud_project_user.user[each.key].id
}

resource "ovh_cloud_project_user_s3_policy" "policy" {
  for_each = var.users

  service_name = local.resource_service_name
  user_id      = ovh_cloud_project_user.user[each.key].id
  policy       = jsonencode(local.user_policies[each.key])

  depends_on = [ovh_cloud_storage_object_bucket.bucket]
}

resource "ovh_okms_secret" "credential" {
  for_each = var.users

  # Credentials are useless until the S3 policy exists, so publish them only after it is attached.
  depends_on = [ovh_cloud_project_user_s3_policy.policy]

  okms_id = data.ovh_okms_resource.kms.id
  path    = "${var.secret_path_prefix}/${each.key}"

  metadata = {
    max_versions = 10
    # Must stay false: with true, OVHcloud rejects every update unless the caller passes the current
    # version in `cas`, which a module cannot compute.
    cas_required             = false
    deactivate_version_after = "0s"
    custom_metadata = merge(var.secret_custom_metadata, each.value.description == null ? {} : { description = each.value.description }, {
      managed_by = "ovh-object-storage"
      user       = each.key
      type       = "s3-credential"
    })
  }

  version = {
    data = jsonencode({
      access_key_id     = ovh_cloud_project_user_s3_credential.credential[each.key].access_key_id
      secret_access_key = ovh_cloud_project_user_s3_credential.credential[each.key].secret_access_key
      region            = local.user_regions[each.key][0]
      endpoint          = "https://s3.${lower(local.user_regions[each.key][0])}.io.cloud.ovh.net"
      buckets           = [for bkey in sort(keys(each.value.buckets)) : local.bucket_names[bkey]]
    })
  }
}

# Service account users, one pair per bucket with service_accounts_create.
resource "ovh_cloud_project_user" "access" {
  for_each = local.access_accounts

  service_name = local.resource_service_name
  # Only a label: OVHcloud generates the username (user-xxxx), see the access_users output.
  description = each.value.description
  role_names  = ["objectstore_operator"]

  lifecycle {
    precondition {
      condition     = local.service_name != null
      error_message = "Could not find exactly one OVHcloud Public Cloud project. Check project_id or project_name; project_id takes precedence."
    }
  }
}

resource "ovh_cloud_project_user_s3_credential" "access" {
  for_each = local.access_accounts

  service_name = local.resource_service_name
  user_id      = ovh_cloud_project_user.access[each.key].id
}

resource "ovh_cloud_project_user_s3_policy" "access" {
  for_each = local.access_accounts

  service_name = local.resource_service_name
  user_id      = ovh_cloud_project_user.access[each.key].id
  policy       = jsonencode(local.access_policies[each.key])

  depends_on = [ovh_cloud_storage_object_bucket.bucket]
}

resource "ovh_okms_secret" "access" {
  for_each = local.access_accounts

  okms_id = data.ovh_okms_resource.kms.id
  path    = each.value.secret_path

  # Credentials are useless until the S3 policy exists, so publish them only after it is attached.
  depends_on = [ovh_cloud_project_user_s3_policy.access]

  metadata = {
    max_versions = 10
    # Must stay false: with true, OVHcloud rejects every update unless the caller passes the current
    # version in `cas`, which a module cannot compute.
    cas_required             = false
    deactivate_version_after = "0s"
    custom_metadata = merge(var.secret_custom_metadata, {
      managed_by = "ovh-object-storage"
      group      = each.value.group
      mode       = each.value.mode
      type       = "s3-access"
    })
  }

  version = {
    data = jsonencode({
      description       = ovh_cloud_project_user.access[each.key].description
      access_key_id     = ovh_cloud_project_user_s3_credential.access[each.key].access_key_id
      secret_access_key = ovh_cloud_project_user_s3_credential.access[each.key].secret_access_key
      bucket            = local.bucket_names[each.value.bucket]
      region            = var.buckets[each.value.bucket].region
      endpoint          = "https://s3.${lower(var.buckets[each.value.bucket].region)}.io.cloud.ovh.net"
    })
  }
}

# Existing Public Cloud users (extra_users). The module does not create, change or delete them: it only
# attaches one S3 policy per user, which replaces any S3 policy the user already had. The user must
# already have the objectstore_operator role, and every bucket of a user must be declared in the same
# module instance, or two instances would overwrite each other's policy.
resource "ovh_cloud_project_user_s3_policy" "extra" {
  for_each = local.extra_grants

  service_name = local.resource_service_name
  user_id      = try(local.extra_users_by_name[each.key].user_id, null)
  policy       = jsonencode(local.extra_policies[each.key])

  depends_on = [ovh_cloud_storage_object_bucket.bucket]

  lifecycle {
    precondition {
      condition     = local.service_name != null
      error_message = "Could not find exactly one OVHcloud Public Cloud project. Check project_id or project_name; project_id takes precedence."
    }

    precondition {
      condition     = contains(keys(local.extra_users_by_name), each.key)
      error_message = "No Public Cloud user with username ${each.key} in the project. extra_users keys are the usernames shown in the OVHcloud Public Cloud users list."
    }

    precondition {
      condition     = contains([for r in try(local.extra_users_by_name[each.key].roles, []) : r.name], "objectstore_operator")
      error_message = "The Public Cloud user ${each.key} does not have the objectstore_operator role. Grant it before applying; this module does not manage roles of existing users."
    }
  }
}
