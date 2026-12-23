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
