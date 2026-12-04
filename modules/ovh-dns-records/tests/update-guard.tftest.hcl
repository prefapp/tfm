# The provider leaves an empty subdomain out of the request when it updates a record in place. Moving a
# record to the apex is therefore applied as a replacement, driven by terraform_data.update_guard.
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
    condition     = terraform_data.update_guard["www"].input == { apex = false }
    error_message = "A record with a subdomain must not be marked as apex."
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

run "removing_the_ttl_stays_an_update" {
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
    condition     = terraform_data.update_guard["www"].input == { apex = false }
    error_message = "Removing the ttl must stay an in-place update: the provider sends ttl 0, which means the zone TTL."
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
    condition     = terraform_data.update_guard["www"].input == { apex = false }
    error_message = "Renaming a record, changing its target or its ttl must stay an in-place update."
  }
}
