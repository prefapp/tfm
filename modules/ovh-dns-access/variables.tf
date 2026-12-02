variable "zone_name" {
  description = "Name of the existing DNS zone the identity gets access to, for example example.com."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^([a-z0-9]([-a-z0-9]*[a-z0-9])?\\.)+[a-z]{2,}$", var.zone_name))
    error_message = "zone_name must be a lowercase DNS name such as example.com."
  }
}

variable "zone_urn" {
  description = "IAM URN of the zone. When null it is read with the ovh_domain_zone data source, which needs read access to the zone. Pass the zone_urn output of ovh-dns-zone to avoid that read."
  type        = string
  default     = null
}

variable "service_account_name" {
  description = "Name of the OAuth2 service account. It is also the default name of the IAM policy."
  type        = string
  nullable    = false

  validation {
    condition     = trimspace(var.service_account_name) != ""
    error_message = "service_account_name must not be empty."
  }
}

variable "service_account_description" {
  description = "Description of the OAuth2 service account. Defaults to a generated text."
  type        = string
  default     = null
}

variable "manage_identity" {
  description = <<-EOT
    true (default): the module owns the OAuth2 service account, creating it or adopting it through
    import_existing.client_id. false: the service account already exists and is only referenced
    through client_id.
  EOT
  type        = bool
  default     = true
  nullable    = false
}

variable "client_id" {
  description = "Client ID of an existing OAuth2 service account. Required when manage_identity is false."
  type        = string
  default     = null
}

variable "identity_urn" {
  description = "IAM identity URN of the existing service account. Only used when manage_identity is false. When null it is read from client_id with the ovh_me_api_oauth2_client data source, which needs read access to OAuth2 clients."
  type        = string
  default     = null
}

variable "client_secret" {
  description = "Client secret of an existing service account. Only needed to publish it to OKMS when manage_identity is false."
  type        = string
  default     = null
  sensitive   = true
}

variable "manage_policy" {
  description = "Manage the IAM policy that grants allowed_actions on the zone to the service account. Set to false when the policy is created by someone else."
  type        = bool
  default     = true
  nullable    = false
}

variable "policy_name" {
  description = "Name of the IAM policy, which must be unique in the account. Defaults to service_account_name."
  type        = string
  default     = null
}

variable "policy_description" {
  description = "Description of the IAM policy. Defaults to a generated text. When adopting an existing policy it must match the existing description, or the plan proposes an update."
  type        = string
  default     = null
}

variable "allowed_actions" {
  description = "IAM actions granted on the zone. Wildcards are not accepted. The default is the minimum set an external DNS controller needs to read and write records."
  type        = list(string)
  nullable    = false
  default = [
    "dnsZone:apiovh:get",
    "dnsZone:apiovh:soa/get",
    "dnsZone:apiovh:record/get",
    "dnsZone:apiovh:record/create",
    "dnsZone:apiovh:record/edit",
    "dnsZone:apiovh:record/delete",
    "dnsZone:apiovh:refresh",
  ]

  validation {
    condition     = length(var.allowed_actions) > 0 && alltrue([for action in var.allowed_actions : can(regex("^dnsZone:apiovh:[A-Za-z/]+$", action))])
    error_message = "allowed_actions must be a non-empty list of dnsZone:apiovh:<action> entries without wildcards."
  }
}

variable "import_existing" {
  description = <<-EOT
    IDs of resources that already exist and must be adopted into the state instead of created.
    client_id adopts the service account (only with manage_identity = true) and policy_id adopts the
    IAM policy (only with manage_policy = true). The configuration must match the existing resource,
    otherwise the plan proposes an update.
  EOT
  type = object({
    client_id = optional(string)
    policy_id = optional(string)
  })
  default  = {}
  nullable = false
}

variable "publish_to_okms" {
  description = "Publish the service account credentials as a new secret in OVHcloud Secret Manager (OKMS). The path must be new, because ovh_okms_secret cannot be imported."
  type        = bool
  default     = true
  nullable    = false
}

variable "okms_id" {
  description = "OVHcloud Secret Manager (OKMS) service ID. Required when publish_to_okms is true."
  type        = string
  default     = null
}

variable "secret_path" {
  description = "OKMS path of the credentials secret. Required when publish_to_okms is true and immutable after creation."
  type        = string
  default     = null
}

variable "endpoint" {
  description = "OVHcloud API endpoint name stored in the published secret."
  type        = string
  default     = "ovh-eu"
  nullable    = false
}
