output "zone_name" {
  description = "Name of the DNS zone."
  value       = ovh_domain_zone.this.name
}

output "zone_urn" {
  description = "IAM URN of the DNS zone, to be used as the resource of an IAM policy."
  value       = ovh_domain_zone.this.urn
}

output "name_servers" {
  description = "Name servers that host the DNS zone."
  value       = ovh_domain_zone.this.name_servers
}

output "dnssec_supported" {
  description = "Whether DNSSEC is supported by the zone."
  value       = ovh_domain_zone.this.dnssec_supported
}

output "imported" {
  description = "true when the zone was adopted from an existing one, false when this module ordered it."
  value       = !var.create_zone
}
