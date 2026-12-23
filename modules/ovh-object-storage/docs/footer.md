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
- **OVHcloud Terraform provider**: [`ovh_cloud_storage_object_bucket`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_storage_object_bucket), [`ovh_cloud_storage_object_bucket_lifecycle`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_storage_object_bucket_lifecycle), [`ovh_cloud_project_user_s3_policy`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_project_user_s3_policy)

## Support

For questions, issues, or contributions related to this module, visit the [repository issue tracker](https://github.com/prefapp/tfm/issues).
