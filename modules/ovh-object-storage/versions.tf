terraform {
  required_version = ">= 1.9.0"
  required_providers {
    ovh = {
      source  = "ovh/ovh"
      version = "~> 2.26" # ovh_cloud_storage_object_bucket_lifecycle was added in 2.26.0
    }
  }
}

# The S3 secret keys are stored in Terraform state (ovh_cloud_project_user_s3_credential)
# and in OKMS secret versions. Use an encrypted, access-restricted state backend.
