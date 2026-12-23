locals {
  # The project is matched by project_id or service_name (project_id takes precedence), or else by name or description.
  # The provider's service_name, not project_id, is what every Public Cloud resource path uses.
  selected_projects = [
    for project in data.ovh_cloud_projects.projects.projects : project
    if var.project_id != null ? (
      project.project_id == var.project_id || project.service_name == var.project_id
      ) : (
      var.project_name != null ? (
        lower(project.project_name) == lower(var.project_name) || lower(project.description) == lower(var.project_name)
      ) : false
    )
  ]
  service_name = try(one(local.selected_projects).service_name, null)
  # Never null in resource arguments, so an unknown project fails on the precondition message and not on a missing argument.
  resource_service_name = coalesce(local.service_name, "unknown-project")

  bucket_names = { for key, b in var.buckets : key => coalesce(b.name, key) }

  buckets_with_lifecycle = { for key, b in var.buckets : key => b if length(b.lifecycle_rules) > 0 }

  user_actions = {
    read            = ["s3:GetObject"]
    readwrite       = ["s3:GetObject", "s3:PutObject", "s3:AbortMultipartUpload", "s3:ListMultipartUploadParts"]
    readwritedelete = ["s3:GetObject", "s3:PutObject", "s3:AbortMultipartUpload", "s3:ListMultipartUploadParts", "s3:DeleteObject"]
  }
  bucket_actions = ["s3:ListBucket", "s3:ListBucketVersions", "s3:ListBucketMultipartUploads", "s3:GetBucketLocation"]

  user_policies = {
    for ukey, user in var.users : ukey => {
      Statement = flatten([
        for i, bkey in sort(keys(user.buckets)) : [
          {
            # Sid is an index, not the bucket key: keys such as "logs-prod" and "logsprod" would collide.
            Sid      = "Bucket${i}"
            Effect   = "Allow"
            Action   = local.bucket_actions
            Resource = ["arn:aws:s3:::${local.bucket_names[bkey]}"]
          },
          {
            Sid      = "Objects${i}"
            Effect   = "Allow"
            Action   = local.user_actions[user.buckets[bkey].access]
            Resource = ["arn:aws:s3:::${local.bucket_names[bkey]}/${user.buckets[bkey].prefix == null ? "*" : "${trimsuffix(user.buckets[bkey].prefix, "/")}/*"}"]
          }
        ]
      ])
    }
  }

  access_modes = { ro = "read", rw = "readwritedelete" }

  # One OpenStack user per bucket and mode (description <bucket>-ro / <bucket>-rw; OVHcloud generates the username) for each bucket with service_accounts_create.
  # Each user has its own OKMS secret, so ro and rw can get different OKMS permissions.
  access_accounts = merge([
    for bkey, b in var.buckets : {
      for mode in keys(local.access_modes) : "${bkey}/sa/${mode}" => {
        bucket      = bkey
        mode        = mode
        group       = "${bkey}/sa"
        secret_path = "${var.secret_path_prefix}/${local.bucket_names[bkey]}/sa/${mode}"
        description = "${local.bucket_names[bkey]}-${mode}"
      }
    } if b.service_accounts_create
  ]...)

  access_policies = {
    for key, acc in local.access_accounts : key => {
      Statement = [
        {
          Sid      = "Bucket"
          Effect   = "Allow"
          Action   = local.bucket_actions
          Resource = ["arn:aws:s3:::${local.bucket_names[acc.bucket]}"]
        },
        {
          Sid      = "Objects"
          Effect   = "Allow"
          Action   = local.user_actions[local.access_modes[acc.mode]]
          Resource = ["arn:aws:s3:::${local.bucket_names[acc.bucket]}/*"]
        }
      ]
    }
  }

  # Existing Public Cloud users (extra_users), with the buckets and mode each one is granted.
  extra_grants = {
    for username in distinct(flatten([for b in var.buckets : keys(b.extra_users)])) : username => {
      for bkey, b in var.buckets : bkey => b.extra_users[username] if contains(keys(b.extra_users), username)
    }
  }

  extra_users_by_name = length(local.extra_grants) == 0 ? {} : { for u in data.ovh_cloud_project_users.existing[0].users : u.username => u }

  # A user has a single S3 policy, so it holds one pair of statements per bucket.
  extra_policies = {
    for username, grants in local.extra_grants : username => {
      Statement = flatten([
        for i, bkey in sort(keys(grants)) : [
          {
            Sid      = "Bucket${i}"
            Effect   = "Allow"
            Action   = local.bucket_actions
            Resource = ["arn:aws:s3:::${local.bucket_names[bkey]}"]
          },
          {
            Sid      = "Objects${i}"
            Effect   = "Allow"
            Action   = local.user_actions[local.access_modes[grants[bkey]]]
            Resource = ["arn:aws:s3:::${local.bucket_names[bkey]}/*"]
          }
        ]
      ])
    }
  }

  user_regions = { for ukey, user in var.users : ukey => distinct([for bkey in keys(user.buckets) : var.buckets[bkey].region]) }
}

data "ovh_cloud_projects" "projects" {}

# Only read when some bucket grants access to existing users.
data "ovh_cloud_project_users" "existing" {
  count = length(local.extra_grants) == 0 ? 0 : 1

  service_name = local.resource_service_name
}

data "ovh_okms_resource" "kms" {
  id = var.okms_id
}
