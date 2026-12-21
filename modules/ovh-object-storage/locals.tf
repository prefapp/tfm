locals {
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

  user_regions = { for ukey, user in var.users : ukey => distinct([for bkey in keys(user.buckets) : var.buckets[bkey].region]) }
}

data "ovh_cloud_projects" "projects" {}

data "ovh_okms_resource" "kms" {
  id = var.okms_id
}
