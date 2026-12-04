mock_provider "ovh" {
  alias = "mock"
}

variables {
  zone_name = "example.com"
}

run "manages_no_records_by_default" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  assert {
    condition     = length(ovh_domain_zone_record.this) == 0
    error_message = "No record may be managed unless declared."
  }
}

run "creates_the_declared_records_in_the_zone" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    records = {
      www = { subdomain = "www", fieldtype = "CNAME", target = "example.com." }
      spf = { subdomain = "", fieldtype = "TXT", target = "\"v=spf1 -all\"", ttl = 3600 }
    }
  }

  assert {
    condition     = length(ovh_domain_zone_record.this) == 2
    error_message = "One resource per declared record."
  }

  assert {
    condition     = ovh_domain_zone_record.this["spf"].ttl == 3600 && ovh_domain_zone_record.this["www"].ttl == null
    error_message = "ttl must only be set when declared."
  }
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

run "rejects_a_ttl_below_the_minimum" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    records = {
      www = { subdomain = "www", fieldtype = "A", target = "192.0.2.1", ttl = 30 }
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
      www = { subdomain = "www", fieldtype = "cname", target = "example.com." }
    }
  }

  expect_failures = [var.records]
}

run "rejects_an_empty_target" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    records = {
      www = { subdomain = "www", fieldtype = "A", target = " " }
    }
  }

  expect_failures = [var.records]
}
