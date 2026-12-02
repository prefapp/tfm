mock_provider "ovh" {
  alias = "mock"
}

variables {
  zone_name            = "example.com"
  zone_urn             = "urn:v1:eu:resource:dnsZone:example.com"
  service_account_name = "example-external-dns"
  okms_id              = "00000000-0000-0000-0000-000000000000"
  secret_path          = "dns/example/external-dns/ovh"
}

run "creates_identity_policy_and_secret_by_default" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  assert {
    condition     = length(ovh_me_api_oauth2_client.this) == 1 && length(ovh_iam_policy.dns) == 1 && length(ovh_okms_secret.credentials) == 1
    error_message = "The default mode must manage the identity, the policy and the secret."
  }

  assert {
    condition     = ovh_me_api_oauth2_client.this[0].discard_client_secret == false
    error_message = "The client secret must be kept in the state when it is published."
  }

  assert {
    condition     = length(data.ovh_domain_zone.this) == 0
    error_message = "The zone must not be read when zone_urn is provided."
  }

  assert {
    condition     = length(ovh_iam_policy.dns[0].resources) == 1 && contains(ovh_iam_policy.dns[0].resources, "urn:v1:eu:resource:dnsZone:example.com")
    error_message = "The policy must be scoped to the zone URN only."
  }
}

run "discards_the_secret_when_it_is_not_published" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    publish_to_okms = false
  }

  assert {
    condition     = ovh_me_api_oauth2_client.this[0].discard_client_secret == true
    error_message = "The client secret must be discarded when it is not published."
  }

  assert {
    condition     = length(ovh_okms_secret.credentials) == 0
    error_message = "No secret must be created when publishing is disabled."
  }
}

run "existing_identity_needs_no_client_resource" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    manage_identity = false
    client_id       = "EU.0000000000000000"
    identity_urn    = "urn:v1:eu:identity:credential:account-ovh/oauth2-EU.0000000000000000"
    publish_to_okms = false
  }

  assert {
    condition     = length(ovh_me_api_oauth2_client.this) == 0 && length(data.ovh_me_api_oauth2_client.existing) == 0
    error_message = "No client must be created or read when identity_urn is provided."
  }

  assert {
    condition     = length(ovh_iam_policy.dns) == 1
    error_message = "The policy must still be managed for an existing identity."
  }
}

run "existing_identity_can_publish_a_provided_secret" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    manage_identity = false
    client_id       = "EU.0000000000000000"
    identity_urn    = "urn:v1:eu:identity:credential:account-ovh/oauth2-EU.0000000000000000"
    client_secret   = "not-a-real-secret"
  }

  assert {
    condition     = length(ovh_okms_secret.credentials) == 1
    error_message = "A provided client secret must allow publishing."
  }
}

run "policy_can_be_left_to_someone_else" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    manage_policy = false
  }

  assert {
    condition     = length(ovh_iam_policy.dns) == 0
    error_message = "No policy must be created when manage_policy is false."
  }
}

run "reject_existing_identity_without_secret_to_publish" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    manage_identity = false
    client_id       = "EU.0000000000000000"
    identity_urn    = "urn:v1:eu:identity:credential:account-ovh/oauth2-EU.0000000000000000"
  }

  expect_failures = [ovh_okms_secret.credentials]
}

run "reject_publishing_without_okms" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    okms_id = null
  }

  expect_failures = [ovh_okms_secret.credentials]
}

run "reject_existing_identity_without_client_id" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    manage_identity = false
    publish_to_okms = false
  }

  expect_failures = [data.ovh_me_api_oauth2_client.existing]
}

run "reject_wildcard_actions" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    allowed_actions = ["dnsZone:apiovh:*"]
  }

  expect_failures = [var.allowed_actions]
}

run "reject_actions_outside_dns_zone" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    allowed_actions = ["account:apiovh:iam/policy/create"]
  }

  expect_failures = [var.allowed_actions]
}

run "reject_invalid_zone_name" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    zone_name = "Not A Zone"
  }

  expect_failures = [var.zone_name]
}
