mock_provider "ovh" {
  alias = "mock"

  # The zone postcondition compares the managed zone name with var.zone_name.
  mock_resource "ovh_domain_zone" {
    defaults = {
      name = "example.com"
    }
  }

  mock_data "ovh_order_cart_product_plan" {
    defaults = {
      selected_price = [{
        capacities       = ["renew"]
        description      = "zone"
        duration         = "P1Y"
        interval         = 1
        maximum_quantity = 1
        maximum_repeat   = 1
        minimum_quantity = 1
        minimum_repeat   = 1
        price = [{
          currency_code = "EUR"
          text          = "0"
          value         = 0
        }]
        price_in_ucents = 0
        pricing_mode    = "default"
        pricing_type    = "rental"
      }]
    }
  }
}

# create_zone = true avoids the import block, which makes the OpenTofu mock provider panic.
variables {
  zone_name      = "example.com"
  create_zone    = true
  ovh_subsidiary = "ES"
  okms_id        = "00000000-0000-0000-0000-000000000000"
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
    condition     = length(ovh_iam_policy.dns.resources) == 1
    error_message = "The policy must be scoped to a single resource, the zone."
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

run "orders_the_zone_only_when_asked" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  assert {
    condition     = length(data.ovh_order_cart.cart) == 1
    error_message = "create_zone = true must open a cart."
  }
}

run "manages_no_records_by_default" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  assert {
    condition     = length(ovh_domain_zone_record.this) == 0
    error_message = "No record must be managed unless records is set."
  }
}

run "creates_the_declared_records" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    records = {
      www = { subdomain = "www", fieldtype = "CNAME", target = "example.com." }
      txt = { subdomain = "", fieldtype = "TXT", target = "\"v=spf1 -all\"", ttl = 300 }
    }
  }

  assert {
    condition     = length(ovh_domain_zone_record.this) == 2 && ovh_domain_zone_record.this["www"].fieldtype == "CNAME" && ovh_domain_zone_record.this["txt"].ttl == 300
    error_message = "Each entry of records must become a record with its own values."
  }
}

run "rejects_a_ttl_below_the_minimum" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    records = {
      low = { subdomain = "low", fieldtype = "A", target = "192.0.2.1", ttl = 30 }
    }
  }

  expect_failures = [var.records]
}

run "rejects_a_lowercase_record_type" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    records = {
      bad = { subdomain = "bad", fieldtype = "a", target = "192.0.2.1" }
    }
  }

  expect_failures = [var.records]
}

run "accepts_defaults_without_ttl_or_service_account_name" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    records = {
      www = { subdomain = "www", fieldtype = "CNAME", target = "example.com." }
    }
  }
}

run "accepts_a_punycode_tld" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  override_resource {
    target = ovh_domain_zone.this
    values = {
      name = "example.xn--fiqs8s"
    }
  }

  variables {
    zone_name = "example.xn--fiqs8s"
  }
}
