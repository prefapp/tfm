# Service account, zone policy and credentials secret with every default:
# the service account is dns-manager-example-com and the secret path is
# dns/example-com/service-account.
# The ovh provider is configured by the caller (environment variables or a
# provider block), not by this module.
module "ovh_dns_access" {
  source = "../.."

  zone_name = "example.com"
  okms_id   = "00000000-0000-0000-0000-000000000000"
}

output "secret_path" {
  description = "OKMS path of the credentials."
  value       = module.ovh_dns_access.okms_secret_path
}
