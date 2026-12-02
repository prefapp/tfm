locals {
  zone_slug = replace(var.zone_name, ".", "-")

  zone_urn = var.zone_urn != null ? var.zone_urn : data.ovh_domain_zone.this[0].urn

  service_account_name = coalesce(var.service_account_name, "dns-manager-${local.zone_slug}")
  secret_path          = coalesce(var.secret_path, "dns/${local.zone_slug}/service-account")

  policy_name        = coalesce(var.policy_name, local.service_account_name)
  policy_description = coalesce(var.policy_description, "DNS record management on ${var.zone_name}")

  identities = distinct(concat(
    [ovh_me_api_oauth2_client.dns.identity],
    var.additional_identity_urns,
  ))
}

data "ovh_domain_zone" "this" {
  count = var.zone_urn == null ? 1 : 0

  name = var.zone_name
}

resource "ovh_me_api_oauth2_client" "dns" {
  name        = local.service_account_name
  description = coalesce(var.service_account_description, "DNS record management on ${var.zone_name}")
  flow        = "CLIENT_CREDENTIALS"
}

resource "ovh_iam_policy" "dns" {
  name        = local.policy_name
  description = local.policy_description
  identities  = local.identities
  resources   = [local.zone_urn]
  allow       = var.allowed_actions
}

resource "ovh_okms_secret" "credentials" {
  okms_id = var.okms_id
  path    = local.secret_path

  metadata = {
    custom_metadata = {
      zone       = var.zone_name
      identity   = local.service_account_name
      managed_by = "ovh-dns-access"
    }
  }

  version = {
    data = jsonencode({
      client_id     = ovh_me_api_oauth2_client.dns.client_id
      client_secret = ovh_me_api_oauth2_client.dns.client_secret
      endpoint      = var.endpoint
    })
  }
}
