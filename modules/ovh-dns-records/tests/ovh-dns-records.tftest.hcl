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
    condition     = ovh_domain_zone_record.this["spf"].ttl == 3600
    error_message = "A declared ttl must be passed to the record."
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

run "rejects_a_subdomain_that_is_the_zone_name" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    records = {
      www = { subdomain = "example.com", fieldtype = "A", target = "192.0.2.1" }
    }
  }

  expect_failures = [var.records]
}

run "rejects_a_subdomain_that_ends_with_the_zone_name" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    records = {
      www = { subdomain = "www.example.com", fieldtype = "A", target = "192.0.2.1" }
    }
  }

  expect_failures = [var.records]
}

run "rejects_a_subdomain_that_ends_with_a_dot" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    records = {
      www = { subdomain = "www.", fieldtype = "A", target = "192.0.2.1" }
    }
  }

  expect_failures = [var.records]
}

run "accepts_nested_relative_subdomains_and_the_apex" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    records = {
      apex   = { subdomain = "", fieldtype = "A", target = "192.0.2.1" }
      nested = { subdomain = "a.b", fieldtype = "A", target = "192.0.2.1" }
      other  = { subdomain = "www.example", fieldtype = "A", target = "192.0.2.1" }
    }
  }

  assert {
    condition     = length(ovh_domain_zone_record.this) == 3
    error_message = "Relative names, including nested ones and the apex, must be accepted."
  }
}

run "rejects_duplicate_records" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    records = {
      one = { subdomain = "www", fieldtype = "A", target = "192.0.2.1" }
      two = { subdomain = "www", fieldtype = "A", target = "192.0.2.1" }
    }
  }

  expect_failures = [var.records]
}

run "accepts_records_that_differ_in_target_or_type" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    records = {
      one   = { subdomain = "www", fieldtype = "A", target = "192.0.2.1" }
      two   = { subdomain = "www", fieldtype = "A", target = "192.0.2.2" }
      three = { subdomain = "www", fieldtype = "AAAA", target = "2001:db8::1" }
    }
  }

  assert {
    condition     = length(ovh_domain_zone_record.this) == 3
    error_message = "Round-robin records and records of another type must be accepted."
  }
}

run "rejects_a_mixed_case_full_name_as_subdomain" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    records = {
      www = { subdomain = "WWW.EXAMPLE.COM", fieldtype = "A", target = "192.0.2.1" }
    }
  }

  expect_failures = [var.records]
}

run "rejects_duplicate_records_that_differ_only_in_subdomain_case" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    records = {
      lower = { subdomain = "www", fieldtype = "A", target = "192.0.2.1" }
      upper = { subdomain = "WWW", fieldtype = "A", target = "192.0.2.1" }
    }
  }

  expect_failures = [var.records]
}

run "keeps_the_target_case_sensitive" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    records = {
      one = { subdomain = "txt", fieldtype = "TXT", target = "\"Token-ABC\"" }
      two = { subdomain = "txt", fieldtype = "TXT", target = "\"token-abc\"" }
    }
  }

  assert {
    condition     = length(ovh_domain_zone_record.this) == 2
    error_message = "TXT values that differ only by case are different records."
  }
}
