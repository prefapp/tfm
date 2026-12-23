# ovh-object-storage

Owns OVHcloud Object Storage (S3-compatible) buckets in a Public Cloud project, their lifecycle rules, one S3 user per consumer with a policy limited to chosen buckets, optional per-bucket service accounts, S3 policies for existing users, and each user's S3 credentials in an existing OKMS.

Terms below are specific to this module. Cross-cutting vocabulary (Firestartr, ghaps,
`config`, CR, module contract, state boundary, composite module) lives in the root
[`CONTEXT.md`](../../CONTEXT.md); [`CONTEXT-MAP.md`](../../CONTEXT-MAP.md) lists the
other contexts.

## Language

**bucket**:
An Object Storage container in one region. Its name is globally unique and defaults to the map key.

**user**:
A Public Cloud user with the `objectstore_operator` role, one per consumer, with exactly one S3 credential.

**service account**:
A user the module creates for a bucket (`<bucket>-ro` or `<bucket>-rw`) with its own policy and OKMS secret. Created only when `service_accounts_create` is true.

**existing user**:
A Public Cloud user that already exists, named in `extra_users`. The module reads it and attaches one S3 policy; it never creates, changes or deletes the user, and needs it to already have `objectstore_operator`.

**access level**:
`read`, `readwrite` or `readwritedelete`; translated into the S3 actions of the user's policy.

**prefix grant**:
A restriction of a user's object access to keys under a prefix. Bucket listing is not restricted.

**credential secret**:
An OKMS JSON secret holding `access_key_id`, `secret_access_key`, `region`, `endpoint` and the bucket names of one user. Never exposed as an output.

**lifecycle rule**:
An expiration, noncurrent-version expiration or incomplete-multipart cleanup rule. Storage-class transitions are not exposed.
