variable "zone_name" {
  description = "Name of the DNS zone, for example example.com."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^([a-z0-9]([-a-z0-9]*[a-z0-9])?\\.)+[a-z]{2,}$", var.zone_name))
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
