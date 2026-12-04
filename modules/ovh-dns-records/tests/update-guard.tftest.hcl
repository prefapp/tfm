# The provider does not send empty values when it updates a record in place. Moving a record to the apex
# or removing its ttl is therefore applied as a replacement, driven by terraform_data.update_guard.
# These runs check the trigger on top of the state created by the first run.

mock_provider "ovh" {
  alias = "mock"
}

variables {
  zone_name = "example.com"
  records = {
    www = { subdomain = "www", fieldtype = "A", target = "192.0.2.1", ttl = 3600 }
  }
}

run "creates_the_record" {
  command = apply
  providers = {
    ovh = ovh.mock
  }

  assert {
    condition     = terraform_data.update_guard["www"].input == { apex = false, default_ttl = false }
    error_message = "A record with a subdomain and a ttl must not be marked as apex or default ttl."
  }
}

run "moving_to_the_apex_changes_the_trigger" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    records = {
      www = { subdomain = "", fieldtype = "A", target = "192.0.2.1", ttl = 3600 }
    }
  }

  assert {
    condition     = terraform_data.update_guard["www"].input.apex == true
    error_message = "Moving a record to the apex must change the trigger so the record is replaced."
  }
}

run "removing_the_ttl_changes_the_trigger" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    records = {
      www = { subdomain = "www", fieldtype = "A", target = "192.0.2.1" }
    }
  }

  assert {
    condition     = terraform_data.update_guard["www"].input.default_ttl == true
    error_message = "Removing the ttl must change the trigger so the record is replaced."
  }
}

run "other_updates_keep_the_trigger" {
  command = plan
  providers = {
    ovh = ovh.mock
  }

  variables {
    records = {
      www = { subdomain = "web", fieldtype = "A", target = "192.0.2.9", ttl = 7200 }
    }
  }

  assert {
    condition     = terraform_data.update_guard["www"].input == { apex = false, default_ttl = false }
    error_message = "Renaming a record, changing its target or setting another ttl must stay an in-place update."
  }
}
