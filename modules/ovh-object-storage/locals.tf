locals {
  selected_projects = [
    for project in data.ovh_cloud_projects.projects.projects : project
    if var.project_id == null && var.project_name != null && (
      lower(project.project_name) == lower(var.project_name) || lower(project.description) == lower(var.project_name)
    )
  ]
  # project_id is used as the service_name directly; otherwise the project is looked up by name.
  service_name = var.project_id != null ? var.project_id : try(one(local.selected_projects).service_name, null)

  bucket_names = { for key, b in var.buckets : key => coalesce(b.name, key) }

  buckets_with_lifecycle = { for key, b in var.buckets : key => b if length(b.lifecycle_rules) > 0 }

  user_actions = {
    read            = ["s3:GetObject", "s3:GetObjectVersion"]
    readwrite       = ["s3:GetObject", "s3:GetObjectVersion", "s3:PutObject", "s3:AbortMultipartUpload", "s3:ListMultipartUploadParts"]
    readwritedelete = ["s3:GetObject", "s3:GetObjectVersion", "s3:PutObject", "s3:AbortMultipartUpload", "s3:ListMultipartUploadParts", "s3:DeleteObject", "s3:DeleteObjectVersion"]
  }
  bucket_actions = ["s3:ListBucket", "s3:ListBucketVersions", "s3:ListBucketMultipartUploads", "s3:GetBucketLocation"]

  user_policies = {
    for ukey, user in var.users : ukey => {
      Statement = flatten([
        for bkey, grant in user.buckets : [
          {
            Sid      = "Bucket${replace(bkey, "/[^A-Za-z0-9]/", "")}"
            Effect   = "Allow"
            Action   = local.bucket_actions
            Resource = ["arn:aws:s3:::${local.bucket_names[bkey]}"]
          },
          {
            Sid      = "Objects${replace(bkey, "/[^A-Za-z0-9]/", "")}"
            Effect   = "Allow"
            Action   = local.user_actions[grant.access]
            Resource = ["arn:aws:s3:::${local.bucket_names[bkey]}/${grant.prefix == null ? "*" : "${trimsuffix(grant.prefix, "/")}/*"}"]
          }
        ]
      ])
    }
  }

  project_label = coalesce(var.project_name, var.project_id, "project")
  access_modes  = { ro = "read", rw = "readwritedelete" }

  # One OpenStack user per bucket, mode (-ro / -rw) and owner: the bucket's service account or an extra user account.
  # group = OKMS secret holding the ro and rw credentials of the same owner.
  access_accounts = merge(flatten([
    for bkey, b in var.buckets : [
      for owner in concat(b.service_accounts_create ? ["sa"] : [], [for a in b.extra_users : "auth/${a}"]) : {
        for mode in keys(local.access_modes) : "${bkey}/${owner}/${mode}" => {
          bucket      = bkey
          mode        = mode
          group       = "${bkey}/${owner}"
          secret_path = "${var.secret_path_prefix}/${local.bucket_names[bkey]}/${owner}"
          description = owner == "sa" ? "${local.bucket_names[bkey]}-${mode}" : "${local.project_label}-${replace(owner, "/", "-")}-${local.bucket_names[bkey]}-${mode}"
        }
      }
    ]
  ])...)

  access_groups = {
    for acc in values(local.access_accounts) : acc.group => {
      bucket      = acc.bucket
      secret_path = acc.secret_path
    }...
  }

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

  user_regions = { for ukey, user in var.users : ukey => distinct([for bkey in keys(user.buckets) : var.buckets[bkey].region]) }
}

data "ovh_cloud_projects" "projects" {}

data "ovh_okms_resource" "kms" {
  id = var.okms_id
}
