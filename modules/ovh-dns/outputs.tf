output "zone_name" {
  description = "Name of the DNS zone."
  value       = ovh_domain_zone.this.name
}

output "zone_urn" {
  description = "IAM URN of the DNS zone, the resource of the IAM policy."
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

output "zone_imported" {
  description = "true when the zone was adopted from an existing one, false when this module ordered it."
  value       = !var.create_zone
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

output "service_account_name" {
  description = "Name of the OAuth2 service account."
  value       = ovh_me_api_oauth2_client.dns.name
}

output "identity_urn" {
  description = "IAM identity URN of the service account created by this module."
  value       = ovh_me_api_oauth2_client.dns.identity
}

output "client_id" {
  description = "Client ID of the OAuth2 service account."
  value       = ovh_me_api_oauth2_client.dns.client_id
}

output "policy_id" {
  description = "ID of the IAM policy."
  value       = ovh_iam_policy.dns.id
}

output "okms_secret_path" {
  description = "OKMS path of the credentials secret."
  value       = ovh_okms_secret.credentials.path
}

output "allowed_actions" {
  description = "IAM actions granted on the zone."
  value       = var.allowed_actions
}
