variable "project_id" {
  description = "Optional Public Cloud project ID or service_name, resolved against the project list to its service_name; takes precedence over project_name."
  type        = string
  default     = null

  validation {
    condition     = var.project_id == null ? true : length(trimspace(var.project_id)) > 0
    error_message = "project_id must be null or a non-empty string."
  }
}

variable "project_name" {
  description = "Optional Public Cloud project name; matched against project_name and description."
  type        = string
  default     = null

  validation {
    condition     = var.project_id != null ? true : (var.project_name == null ? false : length(trimspace(var.project_name)) > 0)
    error_message = "Set a non-empty project_name or project_id to select the Public Cloud project."
  }
}

variable "okms_id" {
  description = "ID of an existing OKMS where the S3 credentials of each user are stored."
  type        = string

  validation {
    condition     = length(trimspace(var.okms_id)) > 0
    error_message = "okms_id must not be empty."
  }
}

variable "buckets" {
  description = <<-EOT
    Object Storage buckets, keyed by a stable identifier. The bucket name defaults to the key.
    region: OVHcloud Object Storage region (upper-case, e.g. GRA, or EU-WEST-PAR for the 3-AZ offer).
    versioning: bucket versioning status, ENABLED, SUSPENDED or DISABLED (default). S3 does not allow removing versioning once it was enabled: to stop versioning an already versioned bucket set SUSPENDED, never DISABLED.
    encryption: server-side encryption algorithm, AES256 or PLAINTEXT.
    service_accounts_create: when true, creates <bucket name>-ro and <bucket name>-rw OpenStack users (objectstore_operator) with read-only and read-write bucket policies; credentials go to OKMS at <secret_path_prefix>/<bucket name>/sa/ro and /rw.
    extra_users: existing Public Cloud users that get access to this bucket, as a map of username (for example user-AbCd1234) to ro (read) or rw (read, write, delete). The module neither creates nor changes these users and stores no credentials for them: each user must already have the objectstore_operator role and signs in with its own credentials. A user has one S3 policy, which the module sets (replacing any previous one) with a statement per bucket, so declare all the buckets of a user in the same module instance.
    lifecycle_rules: expiration, noncurrent-version expiration and incomplete multipart cleanup. Transitions between storage classes are not exposed.
  EOT
  type = map(object({
    name                    = optional(string)
    region                  = string
    versioning              = optional(string, "DISABLED")
    encryption              = optional(string, "AES256")
    tags                    = optional(map(string), {})
    service_accounts_create = optional(bool, false)
    extra_users             = optional(map(string), {})
    lifecycle_rules = optional(list(object({
      id     = string
      status = optional(string, "ENABLED")
      filter = optional(object({
        prefix = optional(string)
        tags   = optional(map(string))
      }))
      expiration_days                   = optional(number)
      noncurrent_expiration_days        = optional(number)
      noncurrent_versions_to_keep       = optional(number)
      abort_incomplete_multipart_days   = optional(number)
      expired_object_delete_marker_only = optional(bool)
    })), [])
  }))
  default = {}

  validation {
    condition     = alltrue([for b in values(var.buckets) : b.region == upper(b.region)])
    error_message = "Bucket regions must be upper-case (for example GRA or EU-WEST-PAR)."
  }

  validation {
    condition     = alltrue([for b in values(var.buckets) : contains(["ENABLED", "SUSPENDED", "DISABLED"], b.versioning)])
    error_message = "Bucket versioning must be ENABLED, SUSPENDED or DISABLED."
  }

  validation {
    condition     = alltrue([for b in values(var.buckets) : contains(["AES256", "PLAINTEXT"], b.encryption)])
    error_message = "encryption must be AES256 or PLAINTEXT."
  }

  validation {
    condition     = alltrue(flatten([for b in values(var.buckets) : [for u, mode in b.extra_users : can(regex("^[A-Za-z0-9._-]+$", u))]]))
    error_message = "extra_users keys must be Public Cloud usernames made of letters, digits, '.', '_' or '-'."
  }

  validation {
    condition     = alltrue(flatten([for b in values(var.buckets) : [for mode in values(b.extra_users) : contains(["ro", "rw"], mode)]]))
    error_message = "extra_users values must be ro or rw."
  }

  validation {
    condition     = length(distinct([for key, b in var.buckets : coalesce(b.name, key)])) == length(var.buckets)
    error_message = "Bucket names must be unique: two entries resolve to the same name, which would also share OKMS secret paths."
  }

  validation {
    condition = alltrue(flatten([
      for b in values(var.buckets) : [
        for r in b.lifecycle_rules : [
          for v in [r.expiration_days, r.noncurrent_expiration_days, r.noncurrent_versions_to_keep, r.abort_incomplete_multipart_days] : v == null ? true : v >= 1
        ]
      ]
    ]))
    error_message = "Lifecycle day and count values (expiration_days, noncurrent_expiration_days, noncurrent_versions_to_keep, abort_incomplete_multipart_days) must be at least 1."
  }

  validation {
    condition     = alltrue(flatten([for b in values(var.buckets) : [for r in b.lifecycle_rules : contains(["ENABLED", "DISABLED"], r.status)]]))
    error_message = "Lifecycle rule status must be ENABLED or DISABLED."
  }

  validation {
    condition = alltrue(flatten([
      for b in values(var.buckets) : [
        for r in b.lifecycle_rules : b.versioning != "DISABLED" || (r.noncurrent_expiration_days == null && r.noncurrent_versions_to_keep == null)
      ]
    ]))
    error_message = "Noncurrent-version lifecycle settings require versioning to be ENABLED or SUSPENDED on the bucket."
  }

  validation {
    condition = alltrue(flatten([
      for b in values(var.buckets) : [
        for r in b.lifecycle_rules : r.noncurrent_versions_to_keep == null || r.noncurrent_expiration_days != null
      ]
    ]))
    error_message = "noncurrent_versions_to_keep requires noncurrent_expiration_days."
  }

  validation {
    condition = alltrue(flatten([
      for b in values(var.buckets) : [
        for r in b.lifecycle_rules : r.expiration_days != null || r.noncurrent_expiration_days != null || r.abort_incomplete_multipart_days != null || coalesce(r.expired_object_delete_marker_only, false)
      ]
    ]))
    error_message = "Every lifecycle rule must set at least one action."
  }
}

variable "deletion_protection" {
  description = "Block the deletion or replacement of every bucket. To delete a bucket, first apply with false and then remove it in a second apply. It does not protect against removing the whole module block."
  type        = bool
  default     = true
}

variable "users" {
  description = <<-EOT
    S3 users, keyed by a stable identifier. Each user gets one S3 credential, stored in OKMS, and a policy limited to the listed buckets.
    description: optional free text, stored in the custom metadata of the user's OKMS secret; changing it does not rotate the credentials. In OVHcloud the user is always described as "S3 user <key>".
    buckets: map of bucket key (from var.buckets) to access level and optional key prefix.
    access: read (list/get), readwrite (adds put and multipart) or readwritedelete (adds delete).
    prefix: restricts object access to keys under this prefix; bucket-level listing is not restricted. Omit it (null) for the whole bucket; an empty or '/'-only prefix, a leading '/' or the characters '*' and '?' are rejected because they would leave the user without access or widen it.
    All buckets of one user must share the same region.
  EOT
  type = map(object({
    description = optional(string)
    buckets = map(object({
      access = string
      prefix = optional(string)
    }))
  }))
  default = {}

  # Consumer secrets live at <secret_path_prefix>/<user key> and service-account secrets at
  # <secret_path_prefix>/<bucket>/sa/<ro|rw>. A user key without '/' can never equal a service-account path.
  validation {
    condition     = alltrue([for k in keys(var.users) : can(regex("^[A-Za-z0-9][A-Za-z0-9._-]*$", k))])
    error_message = "users keys must start with a letter or digit and contain only letters, digits, '.', '_' or '-' (no '/'), because they become OKMS secret paths."
  }

  validation {
    condition     = alltrue(flatten([for u in values(var.users) : [for b in values(u.buckets) : contains(["read", "readwrite", "readwritedelete"], b.access)]]))
    error_message = "Bucket access must be read, readwrite or readwritedelete."
  }

  validation {
    condition     = alltrue([for u in values(var.users) : length(u.buckets) > 0])
    error_message = "Every user must have access to at least one bucket."
  }

  # A prefix such as "" or "/" would produce the resource "<bucket>//*" and "/app" would produce "<bucket>//app/*":
  # they match only keys that start with "/", so the user would silently lose access. Use null for the whole bucket.
  validation {
    condition = alltrue(flatten([for u in values(var.users) : [
      for b in values(u.buckets) : b.prefix == null ? true : (
        length(trim(b.prefix, "/ ")) > 0 && !startswith(b.prefix, "/") && !can(regex("[*?]", b.prefix))
      )
    ]]))
    error_message = "users[*].buckets[*].prefix must be null (whole bucket) or a non-empty key prefix that does not start with '/' and has no '*' or '?'."
  }

  validation {
    condition     = alltrue(flatten([for u in values(var.users) : [for bkey in keys(u.buckets) : contains(keys(var.buckets), bkey)]]))
    error_message = "Every bucket key in users[*].buckets must exist in var.buckets."
  }
}

variable "secret_path_prefix" {
  description = "OKMS path prefix; each user's credentials are stored at <prefix>/<user key>."
  type        = string
  default     = "object-storage"

  validation {
    condition     = length(trimspace(var.secret_path_prefix)) > 0 && !startswith(var.secret_path_prefix, "/") && !endswith(var.secret_path_prefix, "/")
    error_message = "secret_path_prefix must be non-empty and must not start or end with '/'."
  }
}

variable "secret_custom_metadata" {
  description = "Extra custom metadata added to every OKMS secret."
  type        = map(string)
  default     = {}
}
