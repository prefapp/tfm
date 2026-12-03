variable "zone_name" {
  description = "Name of an existing DNS zone, for example example.com. The credentials used to run the module must have access to it."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^([a-z0-9]([-a-z0-9]*[a-z0-9])?\\.)+([a-z]{2,}|xn--[a-z0-9]([-a-z0-9]*[a-z0-9])?)$", var.zone_name))
    error_message = "zone_name must be a lowercase DNS name such as example.com."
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
