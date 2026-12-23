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
