<!-- BEGIN_TF_DOCS -->
# **OVHcloud Object Storage Terraform Module**

## Overview

This module provisions S3-compatible OVHcloud Object Storage buckets in an existing Public Cloud project, with server-side encryption, optional versioning and lifecycle rules. It also creates one S3 user per consumer, grants each user a policy limited to the buckets (and optional key prefix) it needs, and publishes the user's credentials to an existing OKMS secret.

The module covers three ways of giving access: consumers declared in `users` (one S3 user per consumer, with credentials published to OKMS), per-bucket read-only and read-write service accounts (`service_accounts_create`), and existing Public Cloud users (`extra_users`) that only receive a policy. It is meant for dev, staging and production workspaces alike, and it never creates or changes resources outside the chosen Public Cloud project and OKMS domain.

Buckets, users and their grants are plain maps. Adding another environment, or another region such as `EU-WEST-PAR` for the 3-AZ offer, means adding entries, not changing the module.

## Key Features

- **Buckets**: Name (defaults to the map key), region, AES256 encryption, versioning (`ENABLED`, `SUSPENDED` or `DISABLED`) and tags. A bucket that was ever versioned can only be suspended, not disabled.
- **Deletion protection** (`deletion_protection`, default `true`): blocks deleting or replacing buckets until it is disabled in a previous apply.
- **Lifecycle rules**: Current-version expiration, noncurrent-version expiration keeping the newest N versions, and incomplete multipart cleanup.
- **Least-privilege users**: `read`, `readwrite` or `readwritedelete` per bucket, with an optional key prefix.
- **Service accounts** (`service_accounts_create`, per bucket, default `false`): creates two users per bucket, described as `<bucket>-ro` (read-only policy) and `<bucket>-rw` (read, write, delete), with the `objectstore_operator` role and S3 keys. OVHcloud generates the actual usernames (`user-xxxx`); the `access_users` output lists them. Each user has its own JSON secret in OKMS at `<secret_path_prefix>/<bucket>/sa/ro` and `/rw`, with the S3 keys, bucket, region and endpoint. The OpenStack username and password are not published.
- **Existing users** (`extra_users`, per bucket): map of the username of an existing Public Cloud user to `ro` or `rw`. The module only attaches an S3 policy to that user; it creates no user, no S3 keys and no secret. See [Existing users](#existing-users).
- **Credentials in OKMS**: for `users` entries, access key, secret key, region, endpoint and bucket names stored at `<secret_path_prefix>/<user>`, ready for External Secrets Operator. Credentials are never module outputs.

## Basic Usage

### Buckets with a consumer limited to one prefix

```hcl
module "ovh_object_storage" {
  source = "git::https://github.com/prefapp/tfm.git//modules/ovh-object-storage?ref=ovh-object-storage-vx.y.z"

  project_name = "example-project"
  okms_id      = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"

  buckets = {
    "example-data" = { region = "GRA" }
  }

  users = {
    app = { buckets = { "example-data" = { access = "readwrite", prefix = "app" } } }
  }
}
```

### Versioned bucket with lifecycle rules and per-bucket service accounts

```hcl
module "ovh_object_storage" {
  source = "git::https://github.com/prefapp/tfm.git//modules/ovh-object-storage?ref=ovh-object-storage-vx.y.z"

  project_name = "example-project"
  okms_id      = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"

  buckets = {
    "example-config" = {
      region                  = "GRA"
      versioning              = "ENABLED"
      service_accounts_create = true
      lifecycle_rules = [{
        id                          = "config-noncurrent"
        filter                      = { prefix = "config/" }
        noncurrent_expiration_days  = 1
        noncurrent_versions_to_keep = 3
      }]
    }
  }
}
```

With `service_accounts_create` the credentials land in OKMS at `<secret_path_prefix>/example-config/sa/ro` and `/rw`.

## Existing users

`extra_users` is meant for people (or other identities) that already have a Public Cloud user and sign in with their own username and password:

```hcl
buckets = {
  "example-data" = {
    region      = "GRA"
    extra_users = { "user-AbCd1234" = "rw" }   # username as listed in the Public Cloud users page
  }
}
```

- **Role is a prerequisite.** The user must already have the `objectstore_operator` role. The module does not manage roles of existing users: the provider only assigns roles through the user resource, which would require importing the user (not possible from a module in OpenTofu, and not suitable for CI) and replaces the whole role list. If the role is missing, the plan fails with an explicit error. Grant it in the OVHcloud control panel, or from whichever workspace owns that user.
- **One policy per user.** OVHcloud keeps a single S3 policy per user. The module sets it with a statement pair per bucket the user appears in and replaces any policy the user had. Declare every bucket of a user in the same module instance; two instances (for example two workspaces) naming the same user would overwrite each other's policy.
- **No credentials are stored.** The user signs in with their own credentials and can create S3 keys for themselves; those keys get the same policy.
- **Access level.** `ro` allows list and read; `rw` allows list, read, write and delete. Both cover the whole bucket.
- **Removing a user** from `extra_users` deletes its S3 policy; the user itself is untouched.

## Security notes

- Any user with `objectstore_operator` can create new buckets in the project and generate its own S3 keys, and the creator owns those buckets. The role cannot be narrowed, so audit the project's buckets against the code if that matters.
- Service accounts still have an OpenStack password in the Terraform state. Use an encrypted state backend. It is not published to OKMS.

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9.0 |
| <a name="requirement_ovh"></a> [ovh](#requirement\_ovh) | ~> 2.26 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_ovh"></a> [ovh](#provider\_ovh) | ~> 2.26 |
| <a name="provider_terraform"></a> [terraform](#provider\_terraform) | n/a |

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
| [ovh_cloud_project_user_s3_policy.extra](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_project_user_s3_policy) | resource |
| [ovh_cloud_project_user_s3_policy.policy](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_project_user_s3_policy) | resource |
| [ovh_cloud_storage_object_bucket.bucket](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_storage_object_bucket) | resource |
| [ovh_cloud_storage_object_bucket_lifecycle.lifecycle](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_storage_object_bucket_lifecycle) | resource |
| [ovh_okms_secret.access](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/okms_secret) | resource |
| [ovh_okms_secret.credential](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/okms_secret) | resource |
| [terraform_data.bucket_deletion_guard](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |
| [ovh_cloud_project_users.existing](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/cloud_project_users) | data source |
| [ovh_cloud_projects.projects](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/cloud_projects) | data source |
| [ovh_okms_resource.kms](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/okms_resource) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_buckets"></a> [buckets](#input\_buckets) | Object Storage buckets, keyed by a stable identifier. The bucket name defaults to the key.<br/>region: OVHcloud Object Storage region (upper-case, e.g. GRA, or EU-WEST-PAR for the 3-AZ offer).<br/>versioning: bucket versioning status, ENABLED, SUSPENDED or DISABLED (default). S3 does not allow removing versioning once it was enabled: to stop versioning an already versioned bucket set SUSPENDED, never DISABLED.<br/>encryption: server-side encryption algorithm, AES256 or PLAINTEXT.<br/>service\_accounts\_create: when true, creates <bucket name>-ro and <bucket name>-rw OpenStack users (objectstore\_operator) with read-only and read-write bucket policies; credentials go to OKMS at <secret\_path\_prefix>/<bucket name>/sa/ro and /rw.<br/>extra\_users: existing Public Cloud users that get access to this bucket, as a map of username (for example user-AbCd1234) to ro (read) or rw (read, write, delete). The module neither creates nor changes these users and stores no credentials for them: each user must already have the objectstore\_operator role and signs in with its own credentials. A user has one S3 policy, which the module sets (replacing any previous one) with a statement per bucket, so declare all the buckets of a user in the same module instance.<br/>lifecycle\_rules: expiration, noncurrent-version expiration and incomplete multipart cleanup. Transitions between storage classes are not exposed. | <pre>map(object({<br/>    name                    = optional(string)<br/>    region                  = string<br/>    versioning              = optional(string, "DISABLED")<br/>    encryption              = optional(string, "AES256")<br/>    tags                    = optional(map(string), {})<br/>    service_accounts_create = optional(bool, false)<br/>    extra_users             = optional(map(string), {})<br/>    lifecycle_rules = optional(list(object({<br/>      id     = string<br/>      status = optional(string, "ENABLED")<br/>      filter = optional(object({<br/>        prefix = optional(string)<br/>        tags   = optional(map(string))<br/>      }))<br/>      expiration_days                   = optional(number)<br/>      noncurrent_expiration_days        = optional(number)<br/>      noncurrent_versions_to_keep       = optional(number)<br/>      abort_incomplete_multipart_days   = optional(number)<br/>      expired_object_delete_marker_only = optional(bool)<br/>    })), [])<br/>  }))</pre> | `{}` | no |
| <a name="input_deletion_protection"></a> [deletion\_protection](#input\_deletion\_protection) | Block the deletion or replacement of every bucket. To delete a bucket, first apply with false and then remove it in a second apply. It does not protect against removing the whole module block. | `bool` | `true` | no |
| <a name="input_okms_id"></a> [okms\_id](#input\_okms\_id) | ID of an existing OKMS where the S3 credentials of each user are stored. | `string` | n/a | yes |
| <a name="input_project_id"></a> [project\_id](#input\_project\_id) | Optional Public Cloud project ID or service\_name, resolved against the project list to its service\_name; takes precedence over project\_name. | `string` | `null` | no |
| <a name="input_project_name"></a> [project\_name](#input\_project\_name) | Optional Public Cloud project name; matched against project\_name and description. | `string` | `null` | no |
| <a name="input_secret_custom_metadata"></a> [secret\_custom\_metadata](#input\_secret\_custom\_metadata) | Extra custom metadata added to every OKMS secret. | `map(string)` | `{}` | no |
| <a name="input_secret_path_prefix"></a> [secret\_path\_prefix](#input\_secret\_path\_prefix) | OKMS path prefix; each user's credentials are stored at <prefix>/<user key>. | `string` | `"object-storage"` | no |
| <a name="input_users"></a> [users](#input\_users) | S3 users, keyed by a stable identifier. Each user gets one S3 credential, stored in OKMS, and a policy limited to the listed buckets.<br/>description: optional free text, stored in the custom metadata of the user's OKMS secret; changing it does not rotate the credentials. In OVHcloud the user is always described as "S3 user <key>".<br/>buckets: map of bucket key (from var.buckets) to access level and optional key prefix.<br/>access: read (list/get), readwrite (adds put and multipart) or readwritedelete (adds delete).<br/>prefix: restricts object access to keys under this prefix; bucket-level listing is not restricted. Omit it (null) for the whole bucket; an empty or '/'-only prefix, a leading '/' or the characters '*' and '?' are rejected because they would leave the user without access or widen it.<br/>All buckets of one user must share the same region. | <pre>map(object({<br/>    description = optional(string)<br/>    buckets = map(object({<br/>      access = string<br/>      prefix = optional(string)<br/>    }))<br/>  }))</pre> | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_access_secret_paths"></a> [access\_secret\_paths](#output\_access\_secret\_paths) | OKMS path of the credentials of each service account (<bucket>/sa/ro\|rw), keyed by <bucket>/sa/<mode>. Credentials are never exposed as outputs. |
| <a name="output_access_users"></a> [access\_users](#output\_access\_users) | Service accounts by <bucket>/sa/<mode>: Public Cloud user id and the username OVHcloud generated (the description is <bucket>-ro or <bucket>-rw). Passwords are never exposed. |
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
- Existing-user S3 policy (`extra_users`): `module.ovh_object_storage.ovh_cloud_project_user_s3_policy.extra["<username>"]`

The provider does not document import for `ovh_okms_secret` or the S3 credential; create them through this module.

Changing a bucket's `name` or `region` recreates it. Destroying a bucket can delete its objects, so `deletion_protection` (default `true`) blocks both operations. The block happens during apply, not in the plan. To delete a bucket, apply once with `deletion_protection = false` and remove the bucket in a second apply. The guard does not run if the whole `module` block is removed, because Terraform no longer has its configuration. Versioning can be suspended but not removed from a bucket that had it enabled.

The S3 secret keys are stored in Terraform state and in OKMS secret versions: encrypt the state and restrict access to it.

OVHcloud documents that its Object Storage overwrites the current version when the same key is written and creates no noncurrent versions in some cases. Verify noncurrent-version lifecycle rules against the service before relying on them.

A `prefix` grant restricts object access only; the user can still list the whole bucket. Policies use `arn:aws:s3:::<bucket>` ARNs, as documented by OVHcloud.

The module requires `ovh/ovh` 2.26 or later, the first version with bucket lifecycle rules. It cannot share a root configuration with a module that pins an earlier version, such as `ovh-mysql` (`= 2.25.0`).

Automated tests use provider mocking. `tofu test` runs the full suite (`tests/*.tofutest.hcl`); `terraform test` only runs the input validation checks, because Terraform cannot mock the project list.

## Examples

- [Dev](https://github.com/prefapp/tfm/tree/main/modules/ovh-object-storage/_examples/dev) — two buckets, one with noncurrent-version cleanup, a prefix-scoped writer and a reader.

## Resources

- **OVHcloud Object Storage**: [S3 getting started](https://docs.ovhcloud.com/en/guides/storage-and-backup/object-storage/s3-getting-started-with-object-storage), [endpoints and geoavailability](https://docs.ovhcloud.com/en/guides/storage-and-backup/object-storage/s3-location)
- **OVHcloud Terraform provider**: [`ovh_cloud_storage_object_bucket`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_storage_object_bucket), [`ovh_cloud_storage_object_bucket_lifecycle`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_storage_object_bucket\_lifecycle), [`ovh_cloud_project_user_s3_policy`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_project_user_s3_policy)

## Support

For questions, issues, or contributions related to this module, visit the [repository issue tracker](https://github.com/prefapp/tfm/issues).
<!-- END_TF_DOCS -->
