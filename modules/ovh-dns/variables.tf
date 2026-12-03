variable "zone_name" {
  description = "Name of the DNS zone, for example example.com. It is adopted when it exists and ordered when create_zone is true."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^([a-z0-9]([-a-z0-9]*[a-z0-9])?\\.)+([a-z]{2,}|xn--[a-z0-9]([-a-z0-9]*[a-z0-9])?)$", var.zone_name))
    error_message = "zone_name must be a lowercase DNS name such as example.com."
  }
}

variable "create_zone" {
  description = <<-EOT
    false (default): the zone must already exist in the OVHcloud account. It is imported into the
    state and nothing is ordered. true: the zone is created through the OVHcloud order workflow,
    which needs a default payment method and permissions to place orders.
  EOT
  type        = bool
  default     = false
  nullable    = false
}

variable "ovh_subsidiary" {
  description = "OVHcloud subsidiary used to order the zone. Only used when create_zone is true; defaults to the subsidiary of the authenticated account."
  type        = string
  default     = null
}

variable "zone_template" {
  description = "Template of the zone when it is created: stub (only NS records), basic, minimized or redirect. Ignored when the zone is imported. Changing it later is ignored by this module; it would replace the zone."
  type        = string
  default     = "stub"
  nullable    = false

  validation {
    condition     = contains(["stub", "basic", "minimized", "redirect"], var.zone_template)
    error_message = "zone_template must be one of stub, basic, minimized or redirect."
  }
}

variable "records" {
  description = <<-EOT
    DNS records of the zone managed by this module, indexed by a name of your choice that identifies
    each record in the state. Adding an entry creates the record, changing it updates the record and
    removing it deletes the record. subdomain is the record name relative to the zone and can be an
    empty string for the apex. ttl defaults to the zone TTL and must be at least 60 when set.
  EOT
  type = map(object({
    subdomain = string
    fieldtype = string
    target    = string
    ttl       = optional(number)
  }))
  default  = {}
  nullable = false

  validation {
    condition     = alltrue([for record in values(var.records) : can(regex("^[A-Z]+$", record.fieldtype))])
    error_message = "fieldtype must be an uppercase record type such as A, AAAA, CNAME, TXT, MX or CAA."
  }

  validation {
    condition     = alltrue([for record in values(var.records) : record.ttl == null ? true : record.ttl >= 60])
    error_message = "ttl must be at least 60 when set."
  }

  validation {
    condition     = alltrue([for record in values(var.records) : trimspace(record.target) != ""])
    error_message = "target must not be empty."
  }
}

variable "service_account_name" {
  description = "Name of the OAuth2 service account, which must be unique in the account. Defaults to dns-manager-<zone_name with dots replaced by dashes>. Zones such as a.b.example.com and a-b.example.com derive the same default, so set this explicitly for the second one."
  type        = string
  default     = null

  validation {
    condition     = var.service_account_name == null ? true : trimspace(var.service_account_name) != ""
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
  description = "OKMS path of the credentials secret. Defaults to dns/<zone_name with dots replaced by dashes>/service-account. It must be new and is immutable after creation. Zones such as a.b.example.com and a-b.example.com derive the same default, so set this explicitly for the second one."
  type        = string
  default     = null
}

variable "endpoint" {
  description = "OVHcloud API endpoint name stored in the secret."
  type        = string
  default     = "ovh-eu"
  nullable    = false
}
