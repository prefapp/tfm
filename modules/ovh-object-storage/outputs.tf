output "buckets" {
  description = "Created buckets by key: name, region and S3 endpoint."
  value = {
    for key, bucket in ovh_cloud_storage_object_bucket.bucket : key => {
      name     = bucket.name
      region   = bucket.region
      endpoint = "https://s3.${lower(bucket.region)}.io.cloud.ovh.net"
    }
  }
}

output "user_ids" {
  description = "Public Cloud user ID by user key."
  value       = { for key, user in ovh_cloud_project_user.user : key => user.id }
}

output "secret_paths" {
  description = "OKMS path of each user's S3 credential secret. Credentials are never exposed as outputs."
  value       = { for key, secret in ovh_okms_secret.credential : key => secret.path }
}

output "access_secret_paths" {
  description = "OKMS path of the credentials of each service account (<bucket>/sa/ro|rw), keyed by <bucket>/sa/<mode>. Credentials are never exposed as outputs."
  value       = { for key, secret in ovh_okms_secret.access : key => secret.path }
}

output "access_users" {
  description = "Service accounts by <bucket>/sa/<mode>: Public Cloud user id and the username OVHcloud generated (the description is <bucket>-ro or <bucket>-rw). Passwords are never exposed."
  value       = { for key, user in ovh_cloud_project_user.access : key => { id = user.id, username = user.username, description = user.description } }
}
