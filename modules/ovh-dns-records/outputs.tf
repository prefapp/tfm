output "zone_name" {
  description = "Name of the DNS zone."
  value       = data.ovh_domain_zone.this.name
}

output "zone_urn" {
  description = "IAM URN of the DNS zone."
  value       = data.ovh_domain_zone.this.urn
}

output "name_servers" {
  description = "Name servers that host the DNS zone."
  value       = data.ovh_domain_zone.this.name_servers
}

output "dnssec_supported" {
  description = "Whether DNSSEC is supported by the zone."
  value       = data.ovh_domain_zone.this.dnssec_supported
}

output "records" {
  description = "Records managed by this module, indexed by the keys of the records variable."
  value = {
    for key, record in ovh_domain_zone_record.this : key => {
      id        = record.id
      subdomain = record.subdomain
      fieldtype = record.fieldtype
      target    = record.target
      ttl       = record.ttl
    }
  }
}
