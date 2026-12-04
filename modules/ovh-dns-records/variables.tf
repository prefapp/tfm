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
    removing it deletes the record. subdomain is the record name relative to the zone ("www", or an
    empty string for the apex), never the full name: "www.example.com" or a name ending in a dot would
    create "www.example.com.example.com". ttl defaults to the zone TTL and must be at least 60 when set.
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

  validation {
    condition = alltrue([
      for record in values(var.records) :
      !endswith(record.subdomain, ".") && lower(record.subdomain) != var.zone_name && !endswith(lower(record.subdomain), ".${var.zone_name}")
    ])
    error_message = "subdomain is relative to the zone: use \"www\" (or \"\" for the apex), not \"www.example.com\" or a name ending in a dot."
  }

  validation {
    condition = length(distinct([
      for record in values(var.records) : "${lower(record.subdomain)}|${record.fieldtype}|${record.target}"
    ])) == length(var.records)
    error_message = "Two entries of records describe the same record (subdomain, fieldtype and target). The subdomain is not case sensitive."
  }
}
