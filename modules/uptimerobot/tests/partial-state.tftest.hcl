# `terraform import` imports one object at a time and evaluates the whole configuration against a state
# that does not contain the objects imported later. A refresh-only plan does the same: objects missing from
# the state are not planned. These runs check that references by key to objects not in the state yet do
# not break that evaluation.

mock_provider "uptimerobot" {
  alias = "mock"

  mock_resource "uptimerobot_monitor_group" {
    defaults = { id = "100" }
  }
  mock_resource "uptimerobot_alert_contact" {
    defaults = { id = "200" }
  }
  mock_resource "uptimerobot_integration" {
    defaults = { id = "300" }
  }
  mock_resource "uptimerobot_maintenance_window" {
    defaults = { id = "400" }
  }
  mock_resource "uptimerobot_monitor" {
    defaults = { id = "500" }
  }
  mock_resource "uptimerobot_psp" {
    defaults = { id = "600" }
  }
  mock_resource "uptimerobot_psp_announcement" {
    defaults = { id = "700" }
  }
}

run "first_object_in_the_state" {
  command = apply
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitors = {
      prod = { name = "Prod", type = "HTTP", url = "https://example.com", interval = 300 }
    }
  }
}

run "references_to_objects_not_in_the_state_do_not_fail" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  plan_options {
    mode = refresh-only
  }

  variables {
    monitor_groups = {
      production = { name = "Production" }
    }
    alert_contacts = {
      oncall = { name = "On-call", type = "email", value = "oncall@example.com" }
    }
    integrations = {
      slack = { name = "Slack", type = "slack", value = "https://hooks.slack.com/services/T/B/X" }
    }
    maintenance_windows = {
      sunday = { name = "Sunday", interval = "weekly", time = "02:00:00", duration = 60, days = [7] }
    }
    monitors = {
      prod = {
        name                    = "Prod"
        type                    = "HTTP"
        url                     = "https://example.com"
        interval                = 300
        group                   = "production"
        maintenance_windows     = ["sunday"]
        assigned_alert_contacts = [{ alert_contact = "oncall" }, { integration = "slack" }]
      }
      sandbox = { name = "Sandbox", type = "HTTP", url = "https://sandbox.example.com", interval = 300 }
    }
    psps = {
      public = { name = "Status", monitors = ["prod", "sandbox"] }
    }
    psp_announcements = {
      news = { psp = "public", title = "News", content = "News." }
    }
  }

  assert {
    condition     = output.monitor_ids == { prod = 500 }
    error_message = "Only the monitor in the state is known in a refresh-only evaluation."
  }
}
