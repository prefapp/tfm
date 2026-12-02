output "zone_urn" {
  description = "IAM URN of the zone the policy applies to."
  value       = local.zone_urn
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
