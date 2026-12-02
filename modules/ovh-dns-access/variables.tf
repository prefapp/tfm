variable "zone_name" {
  description = "Name of the existing DNS zone the service account gets access to, for example example.com."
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
  description = "Name of the OAuth2 service account, which must be unique in the account. Defaults to dns-manager-<zone_name with dots replaced by dashes>."
  type        = string
  default     = null

  validation {
    condition     = var.service_account_name == null || trimspace(var.service_account_name) != ""
    error_message = "service_account_name must not be empty."
  }
}

variable "service_account_description" {
  description = "Description of the OAuth2 service account. Defaults to a generated text."
  type        = string
  default     = null
}

variable "additional_identity_urns" {
  description = "IAM identity URNs that receive the same access as the service account created by this module, for example a service account that already exists. Format: urn:v1:<region>:identity:credential:<account>/oauth2-<client_id>."
  type        = list(string)
  default     = []
  nullable    = false

  validation {
    condition     = alltrue([for urn in var.additional_identity_urns : can(regex("^urn:v1:[a-z0-9-]+:identity:", urn))])
    error_message = "additional_identity_urns must be IAM identity URNs that start with urn:v1:<region>:identity:."
  }
}

variable "policy_name" {
  description = "Name of the IAM policy, which must be unique in the account. Defaults to the service account name."
  type        = string
  default     = null
}

variable "policy_description" {
  description = "Description of the IAM policy. Defaults to a generated text."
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

variable "okms_id" {
  description = "OVHcloud Secret Manager (OKMS) service ID where the credentials secret is created."
  type        = string
  nullable    = false
}

variable "secret_path" {
  description = "OKMS path of the credentials secret. Defaults to dns/<zone_name with dots replaced by dashes>/service-account. It must be new and is immutable after creation."
  type        = string
  default     = null
}

variable "endpoint" {
  description = "OVHcloud API endpoint name stored in the secret."
  type        = string
  default     = "ovh-eu"
  nullable    = false
}
