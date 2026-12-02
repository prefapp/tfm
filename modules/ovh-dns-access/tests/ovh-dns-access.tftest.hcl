mock_provider "ovh" {
  alias = "mock"
}

variables {
  zone_name = "example.com"
  zone_urn  = "urn:v1:eu:resource:dnsZone:example.com"
  okms_id   = "00000000-0000-0000-0000-000000000000"
}

run "creates_service_account_policy_and_secret" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  assert {
    condition     = ovh_me_api_oauth2_client.dns.flow == "CLIENT_CREDENTIALS"
    error_message = "The service account must use the CLIENT_CREDENTIALS flow."
  }

  assert {
    condition     = length(ovh_iam_policy.dns.resources) == 1 && contains(ovh_iam_policy.dns.resources, "urn:v1:eu:resource:dnsZone:example.com")
    error_message = "The policy must be scoped to the zone URN only."
  }

  assert {
    condition     = length(data.ovh_domain_zone.this) == 0
    error_message = "The zone must not be read when zone_urn is provided."
  }
}

run "names_are_specific_by_default" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  assert {
    condition     = ovh_me_api_oauth2_client.dns.name == "dns-manager-example-com"
    error_message = "The default service account name must derive from the zone."
  }

  assert {
    condition     = ovh_iam_policy.dns.name == "dns-manager-example-com"
    error_message = "The policy name must default to the service account name."
  }

  assert {
    condition     = ovh_okms_secret.credentials.path == "dns/example-com/service-account"
    error_message = "The default secret path must derive from the zone."
  }
}

run "names_and_path_can_be_overridden" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    service_account_name = "custom-sa"
    policy_name          = "custom-policy"
    secret_path          = "custom/path"
  }

  assert {
    condition     = ovh_me_api_oauth2_client.dns.name == "custom-sa" && ovh_iam_policy.dns.name == "custom-policy" && ovh_okms_secret.credentials.path == "custom/path"
    error_message = "Explicit names and path must win over the defaults."
  }
}

run "grants_the_same_access_to_additional_identities" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    additional_identity_urns = [
      "urn:v1:eu:identity:credential:account-ovh/oauth2-EU.0000000000000000",
    ]
  }

  assert {
    condition     = length(ovh_iam_policy.dns.identities) == 2 && contains(ovh_iam_policy.dns.identities, "urn:v1:eu:identity:credential:account-ovh/oauth2-EU.0000000000000000")
    error_message = "The policy must include the new service account and the additional identity."
  }
}

run "only_the_new_service_account_by_default" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  assert {
    condition     = length(ovh_iam_policy.dns.identities) == 1
    error_message = "Without additional identities the policy must have one identity."
  }
}

run "reads_the_zone_without_zone_urn" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    zone_urn = null
  }

  assert {
    condition     = length(data.ovh_domain_zone.this) == 1
    error_message = "The zone must be read when zone_urn is not provided."
  }
}

run "default_actions_are_exactly_the_dns_record_set" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  assert {
    condition     = length(ovh_iam_policy.dns.allow) == 7 && contains(ovh_iam_policy.dns.allow, "dnsZone:apiovh:refresh") && contains(ovh_iam_policy.dns.allow, "dnsZone:apiovh:record/delete")
    error_message = "The default actions must be the seven dnsZone actions."
  }
}

run "rejects_wildcard_actions" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    allowed_actions = ["dnsZone:apiovh:*"]
  }

  expect_failures = [var.allowed_actions]
}

run "rejects_actions_outside_dns_zone" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    allowed_actions = ["account:apiovh:iam/policy/create"]
  }

  expect_failures = [var.allowed_actions]
}

run "rejects_invalid_zone_name" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    zone_name = "Not A Zone"
  }

  expect_failures = [var.zone_name]
}

run "rejects_malformed_additional_identity" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    additional_identity_urns = ["EU.0000000000000000"]
  }

  expect_failures = [var.additional_identity_urns]
}
