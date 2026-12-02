# Same access for the new service account and for one that already exists,
# with explicit names and secret path. The zone URN comes from the ovh-dns-zone
# module, so the zone is not read again.
module "ovh_dns_access" {
  source = "../.."

  zone_name            = "example.com"
  zone_urn             = "urn:v1:eu:resource:dnsZone:example.com"
  service_account_name = "example-dns-manager"
  okms_id              = "00000000-0000-0000-0000-000000000000"
  secret_path          = "dns/example/ovh"

  additional_identity_urns = [
    "urn:v1:eu:identity:credential:account-ovh/oauth2-EU.0000000000000000",
  ]
}
