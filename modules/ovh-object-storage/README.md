<!-- BEGIN_TF_DOCS -->
# **OVHcloud Object Storage Terraform Module**

## Overview

This module provisions S3-compatible OVHcloud Object Storage buckets in an existing Public Cloud project, with server-side encryption, optional versioning and lifecycle rules. It also creates one S3 user per consumer, grants each user a policy limited to the buckets (and optional key prefix) it needs, and publishes the user's credentials to an existing OKMS secret.

Buckets, users and their grants are plain maps. Adding another environment, or another region such as `EU-WEST-PAR` for the 3-AZ offer, means adding entries, not changing the module.

## Key Features

- **Buckets**: Name (defaults to the map key), region, AES256 encryption, versioning and tags.
- **Lifecycle rules**: Current-version expiration, noncurrent-version expiration keeping the newest N versions, and incomplete multipart cleanup.
- **Least-privilege users**: `read`, `readwrite` or `readwritedelete` per bucket, with an optional key prefix.
- **Service accounts** (`service_accounts_create`, per bucket, default `false`): creates `<bucket>-ro` (read-only policy) and `<bucket>-rw` (read, write, delete) users with the `objectstore_operator` role, a generated OVHcloud password and S3 keys. Each user has its own JSON secret at `<secret_path_prefix>/<bucket>/sa/ro` and `/rw`.
- **Extra users** (`extra_users`, per bucket): list of existing OVHcloud user accounts. Each one gets `<project>-auth-<account>-<bucket>-ro` and `-rw` users, stored at `<secret_path_prefix>/<bucket>/auth/<account>/ro` and `/rw`.
- **Credentials in OKMS**: Access key, secret key, region, endpoint and bucket names stored at `<secret_path_prefix>/<user>`, ready for External Secrets Operator. Credentials are never module outputs.

## Basic Usage

```hcl
module "ovh_object_storage" {
  source = "git::https://github.com/prefapp/tfm.git//modules/ovh-object-storage?ref=ovh-object-storage-vx.y.z"

  project_name = "example-project"
  okms_id      = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"

  buckets = {
    "example-data" = { region = "GRA" }
  }

  users = {
    app = { buckets = { "example-data" = { access = "readwrite" } } }
  }
}
```

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9.0 |
| <a name="requirement_ovh"></a> [ovh](#requirement\_ovh) | ~> 2.25 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_ovh"></a> [ovh](#provider\_ovh) | ~> 2.25 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [ovh_cloud_project_user.access](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_project_user) | resource |
| [ovh_cloud_project_user.user](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_project_user) | resource |
| [ovh_cloud_project_user_s3_credential.access](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_project_user_s3_credential) | resource |
| [ovh_cloud_project_user_s3_credential.credential](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_project_user_s3_credential) | resource |
| [ovh_cloud_project_user_s3_policy.access](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_project_user_s3_policy) | resource |
| [ovh_cloud_project_user_s3_policy.policy](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_project_user_s3_policy) | resource |
| [ovh_cloud_storage_object_bucket.bucket](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_storage_object_bucket) | resource |
| [ovh_cloud_storage_object_bucket_lifecycle.lifecycle](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_storage_object_bucket_lifecycle) | resource |
| [ovh_okms_secret.access](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/okms_secret) | resource |
| [ovh_okms_secret.credential](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/okms_secret) | resource |
| [ovh_cloud_projects.projects](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/cloud_projects) | data source |
| [ovh_okms_resource.kms](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/okms_resource) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_buckets"></a> [buckets](#input\_buckets) | Object Storage buckets, keyed by a stable identifier. The bucket name defaults to the key.<br/>region: OVHcloud Object Storage region (upper-case, e.g. GRA, or EU-WEST-PAR for the 3-AZ offer).<br/>versioning: enables bucket versioning.<br/>encryption: server-side encryption algorithm, AES256 or PLAINTEXT.<br/>service\_accounts\_create: when true, creates <bucket name>-ro and <bucket name>-rw OpenStack users (objectstore\_operator) with read-only and read-write bucket policies; credentials go to OKMS at <secret\_path\_prefix>/<bucket name>/sa/ro and /rw.<br/>extra\_users: names of existing OVHcloud user accounts; each gets <project>-auth-<account>-<bucket name>-ro and -rw users, with credentials in OKMS at <secret\_path\_prefix>/<bucket name>/auth/<account>/ro and /rw.<br/>lifecycle\_rules: expiration, noncurrent-version expiration and incomplete multipart cleanup. Transitions between storage classes are not exposed. | <pre>map(object({<br/>    name                    = optional(string)<br/>    region                  = string<br/>    versioning              = optional(bool, false)<br/>    encryption              = optional(string, "AES256")<br/>    tags                    = optional(map(string), {})<br/>    service_accounts_create = optional(bool, false)<br/>    extra_users             = optional(list(string), [])<br/>    lifecycle_rules = optional(list(object({<br/>      id     = string<br/>      status = optional(string, "ENABLED")<br/>      filter = optional(object({<br/>        prefix = optional(string)<br/>        tags   = optional(map(string))<br/>      }))<br/>      expiration_days                   = optional(number)<br/>      noncurrent_expiration_days        = optional(number)<br/>      noncurrent_versions_to_keep       = optional(number)<br/>      abort_incomplete_multipart_days   = optional(number)<br/>      expired_object_delete_marker_only = optional(bool)<br/>    })), [])<br/>  }))</pre> | `{}` | no |
| <a name="input_okms_id"></a> [okms\_id](#input\_okms\_id) | ID of an existing OKMS where the S3 credentials of each user are stored. | `string` | n/a | yes |
| <a name="input_project_id"></a> [project\_id](#input\_project\_id) | Optional Public Cloud project ID or service\_name; takes precedence over project\_name. | `string` | `null` | no |
| <a name="input_project_name"></a> [project\_name](#input\_project\_name) | Optional Public Cloud project name; matched against project\_name and description. | `string` | `null` | no |
| <a name="input_secret_custom_metadata"></a> [secret\_custom\_metadata](#input\_secret\_custom\_metadata) | Extra custom metadata added to every OKMS secret. | `map(string)` | `{}` | no |
| <a name="input_secret_path_prefix"></a> [secret\_path\_prefix](#input\_secret\_path\_prefix) | OKMS path prefix; each user's credentials are stored at <prefix>/<user key>. | `string` | `"object-storage"` | no |
| <a name="input_users"></a> [users](#input\_users) | S3 users, keyed by a stable identifier. Each user gets one S3 credential, stored in OKMS, and a policy limited to the listed buckets.<br/>buckets: map of bucket key (from var.buckets) to access level and optional key prefix.<br/>access: read (list/get), readwrite (adds put and multipart) or readwritedelete (adds delete).<br/>prefix: restricts object access to keys under this prefix; bucket-level listing is not restricted.<br/>All buckets of one user must share the same region. | <pre>map(object({<br/>    description = optional(string)<br/>    buckets = map(object({<br/>      access = string<br/>      prefix = optional(string)<br/>    }))<br/>  }))</pre> | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_access_secret_paths"></a> [access\_secret\_paths](#output\_access\_secret\_paths) | OKMS path of the credentials of each service account (<bucket>/sa/ro\|rw) and extra user account (<bucket>/auth/<account>/ro\|rw), keyed by <bucket>/<owner>/<mode>. Credentials are never exposed as outputs. |
| <a name="output_buckets"></a> [buckets](#output\_buckets) | Created buckets by key: name, region and S3 endpoint. |
| <a name="output_secret_paths"></a> [secret\_paths](#output\_secret\_paths) | OKMS path of each user's S3 credential secret. Credentials are never exposed as outputs. |
| <a name="output_user_ids"></a> [user\_ids](#output\_user\_ids) | Public Cloud user ID by user key. |

## Import and Lifecycle

Resource addresses assume the caller names the module `ovh_object_storage`:

- Bucket: `module.ovh_object_storage.ovh_cloud_storage_object_bucket.bucket["<key>"]`
- Lifecycle: `module.ovh_object_storage.ovh_cloud_storage_object_bucket_lifecycle.lifecycle["<key>"]`, imported with `<service_name>/<REGION>_<bucket-name>`
- User: `module.ovh_object_storage.ovh_cloud_project_user.user["<key>"]`
- S3 policy: `module.ovh_object_storage.ovh_cloud_project_user_s3_policy.policy["<key>"]`
- OKMS secret: `module.ovh_object_storage.ovh_okms_secret.credential["<key>"]`

The provider does not document import for `ovh_okms_secret` or the S3 credential; create them through this module.

Changing a bucket's `name` or `region` recreates it. Destroying a bucket can delete its objects; there is no deletion guard, so review plans carefully. Versioning can be suspended but not removed from a bucket that had it enabled.

The S3 secret keys are stored in Terraform state and in OKMS secret versions: encrypt the state and restrict access to it.

OVHcloud documents that its Object Storage overwrites the current version when the same key is written and creates no noncurrent versions in some cases. Verify noncurrent-version lifecycle rules against the service before relying on them.

A `prefix` grant restricts object access only; the user can still list the whole bucket. Policies use `arn:aws:s3:::<bucket>` ARNs, as documented by OVHcloud.

Automated tests use provider mocking and require Terraform 1.9 or later.

## Examples

- [Dev](https://github.com/prefapp/tfm/tree/main/modules/ovh-object-storage/_examples/dev) — two buckets, one with noncurrent-version cleanup, a prefix-scoped writer and a reader.

## Resources

- **OVHcloud Object Storage**: [S3 getting started](https://docs.ovhcloud.com/en/guides/storage-and-backup/object-storage/s3-getting-started-with-object-storage), [endpoints and geoavailability](https://docs.ovhcloud.com/en/guides/storage-and-backup/object-storage/s3-location)
- **OVHcloud Terraform provider**: [`ovh_cloud_storage_object_bucket`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_storage_object_bucket), [`ovh_cloud_storage_object_bucket_lifecycle`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_storage_object_bucket\_lifecycle), [`ovh_cloud_project_user_s3_policy`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_project_user_s3_policy)

## Support

For questions, issues, or contributions related to this module, visit the [repository issue tracker](https://github.com/prefapp/tfm/issues).
<!-- END_TF_DOCS -->
