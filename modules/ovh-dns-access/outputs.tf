output "zone_urn" {
  description = "IAM URN of the zone the policy applies to."
  value       = local.zone_urn
}

output "identity_urn" {
  description = "IAM identity URN of the service account."
  value       = local.identity_urn
}

output "client_id" {
  description = "Client ID of the OAuth2 service account."
  value       = local.client_id
}

output "policy_id" {
  description = "ID of the IAM policy, or null when manage_policy is false."
  value       = one(ovh_iam_policy.dns[*].id)
}

output "okms_secret_path" {
  description = "OKMS path of the published credentials, or null when publish_to_okms is false."
  value       = one(ovh_okms_secret.credentials[*].path)
}

output "allowed_actions" {
  description = "IAM actions granted on the zone."
  value       = var.allowed_actions
}
