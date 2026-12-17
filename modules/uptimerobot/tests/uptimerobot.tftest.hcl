# The provider IDs are numeric strings and the module converts them with tonumber(), so the mocked
# resources return numeric IDs instead of the random strings a mock provider generates by default.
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
    defaults = { id = "500", url = "https://heartbeat.uptimerobot.com/mock" }
  }
  mock_resource "uptimerobot_psp" {
    defaults = { id = "600" }
  }
  mock_resource "uptimerobot_psp_announcement" {
    defaults = { id = "700" }
  }
}

run "manages_nothing_by_default" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  assert {
    condition = (
      length(uptimerobot_monitor.this) + length(uptimerobot_monitor_group.this) + length(uptimerobot_alert_contact.this) +
      length(uptimerobot_integration.this) + length(uptimerobot_maintenance_window.this) + length(uptimerobot_psp.this) +
      length(uptimerobot_psp_announcement.this)
    ) == 0
    error_message = "Nothing may be managed unless declared."
  }
}

run "resolves_references_by_key" {
  command = apply
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitor_groups = {
      production = { name = "Production" }
    }
    alert_contacts = {
      oncall = { name = "On-call", type = "email", value = "oncall@example.com" }
    }
    integrations = {
      slack = { name = "Slack", type = "slack", value = "https://hooks.slack.com/services/T/B/X", custom_value = "#alerts" }
    }
    maintenance_windows = {
      sunday = { name = "Sunday", interval = "weekly", time = "02:00:00", duration = 60, days = [7] }
    }
    monitors = {
      api = {
        name     = "API"
        type     = "HTTP"
        url      = "https://api.example.com/health"
        interval = 300
        group    = "production"
        assigned_alert_contacts = [
          { alert_contact = "oncall" },
          { integration = "slack", threshold = 5, recurrence = 30 },
          { alert_contact_id = "999" },
        ]
        maintenance_windows    = ["sunday"]
        maintenance_window_ids = [12345]
      }
    }
    psps = {
      public = { name = "Status", monitors = ["api"], monitor_ids = [777] }
    }
    psp_announcements = {
      maintenance = { psp = "public", title = "Maintenance", content = "Planned maintenance." }
    }
  }

  assert {
    condition     = uptimerobot_monitor.this["api"].group_id == 100
    error_message = "group must resolve to the ID of the monitor group."
  }

  assert {
    condition     = toset([for contact in uptimerobot_monitor.this["api"].assigned_alert_contacts : contact.alert_contact_id]) == toset(["200", "300", "999"])
    error_message = "assigned_alert_contacts must resolve alert contacts, integrations and external IDs."
  }

  assert {
    condition = one([
      for contact in uptimerobot_monitor.this["api"].assigned_alert_contacts : contact if contact.alert_contact_id == "300"
    ]).recurrence == 30
    error_message = "threshold and recurrence must be passed to the assignment."
  }

  assert {
    condition     = uptimerobot_monitor.this["api"].maintenance_window_ids == toset([400, 12345])
    error_message = "maintenance_windows keys and maintenance_window_ids must be merged."
  }

  assert {
    condition     = uptimerobot_psp.this["public"].monitor_ids == toset([500, 777])
    error_message = "PSP monitors keys and monitor_ids must be merged."
  }

  assert {
    condition     = uptimerobot_psp_announcement.this["maintenance"].psp_id == 600
    error_message = "psp must resolve to the ID of the status page."
  }

  assert {
    condition     = output.monitor_ids == { api = 500 }
    error_message = "monitor_ids output must index numeric IDs by key."
  }
}

run "leaves_unset_assignments_unmanaged" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitors = {
      web = { name = "Web", type = "HTTP", url = "https://example.com", interval = 300 }
    }
    psps = {
      public = { name = "Status" }
    }
  }

  assert {
    condition     = uptimerobot_monitor.this["web"].assigned_alert_contacts == null
    error_message = "Unset assigned_alert_contacts must be null so the provider keeps the remote value."
  }

  assert {
    # tags is optional and computed in the provider, so an unset value is unknown at plan time instead of null.
    condition     = uptimerobot_monitor.this["web"].custom_fields == null
    error_message = "Unset custom_fields must be null so the provider keeps the remote value."
  }
}

run "clears_assignments_set_to_empty" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitors = {
      web = {
        name                    = "Web"
        type                    = "HTTP"
        url                     = "https://example.com"
        interval                = 300
        assigned_alert_contacts = []
        maintenance_windows     = []
      }
    }
  }

  assert {
    condition     = length(uptimerobot_monitor.this["web"].assigned_alert_contacts) == 0
    error_message = "An empty assigned_alert_contacts must be sent as an empty set to clear the assignments."
  }

  assert {
    condition     = length(uptimerobot_monitor.this["web"].maintenance_window_ids) == 0
    error_message = "An empty maintenance_windows must be sent as an empty set to clear the assignments."
  }
}

run "keeps_heartbeat_urls_out_of_the_monitors_output" {
  command = apply
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitors = {
      backup = { name = "Nightly backup", type = "HEARTBEAT", interval = 86400, grace_period = 3600 }
    }
  }

  assert {
    condition     = output.monitors["backup"].url == null
    error_message = "Heartbeat URLs must not be exposed in the non-sensitive monitors output."
  }

  assert {
    condition     = nonsensitive(output.heartbeat_urls["backup"]) == "https://heartbeat.uptimerobot.com/mock"
    error_message = "heartbeat_urls must expose the URL of HEARTBEAT monitors."
  }
}

# The mocked provider still runs its own configuration validation, so this run also checks that every
# monitor type, as the module passes it, satisfies the type-specific rules of the provider.
run "accepts_every_monitor_type" {
  command = apply
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitors = {
      http = { name = "HTTP", type = "HTTP", url = "https://example.com", interval = 300 }
      keyword = {
        name              = "Keyword"
        type              = "KEYWORD"
        url               = "https://example.com"
        interval          = 300
        keyword_type      = "ALERT_NOT_EXISTS"
        keyword_value     = "ok"
        keyword_case_type = "CaseInsensitive"
      }
      ping      = { name = "Ping", type = "PING", url = "203.0.113.10", interval = 300 }
      port      = { name = "Port", type = "PORT", url = "db.example.com", port = 5432, interval = 300 }
      heartbeat = { name = "Heartbeat", type = "HEARTBEAT", interval = 3600, grace_period = 300 }
      dns       = { name = "DNS", type = "DNS", url = "example.com", interval = 300, config = { dns_records = { a = ["203.0.113.20"] } } }
      api = {
        name     = "API"
        type     = "API"
        url      = "https://api.example.com/status"
        interval = 300
        config = {
          api_assertions = {
            logic  = "AND"
            checks = [{ property = "status_code", comparison = "equals", target = "200" }]
          }
        }
      }
      udp = {
        name     = "UDP"
        type     = "UDP"
        url      = "dns.example.com"
        port     = 53
        interval = 300
        config   = { udp = { packet_loss_threshold = 50, payload = "ping" } }
      }
    }
  }

  assert {
    condition     = length(uptimerobot_monitor.this) == 8
    error_message = "One monitor per declared type."
  }
}

################################################################################
# Monitor validations
################################################################################

run "rejects_an_unknown_monitor_type" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitors = {
      web = { name = "Web", type = "http", url = "https://example.com", interval = 300 }
    }
  }

  expect_failures = [var.monitors]
}

run "rejects_a_monitor_without_url" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitors = {
      web = { name = "Web", type = "HTTP", interval = 300 }
    }
  }

  expect_failures = [var.monitors]
}

run "rejects_a_heartbeat_with_url" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitors = {
      job = { name = "Job", type = "HEARTBEAT", url = "https://example.com", interval = 300 }
    }
  }

  expect_failures = [var.monitors]
}

run "rejects_uppercase_tags" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitors = {
      web = { name = "Web", type = "HTTP", url = "https://example.com", interval = 300, tags = ["Production"] }
    }
  }

  expect_failures = [var.monitors]
}

run "rejects_an_unknown_group" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitors = {
      web = { name = "Web", type = "HTTP", url = "https://example.com", interval = 300, group = "missing" }
    }
  }

  expect_failures = [var.monitors]
}

run "rejects_group_and_group_id_together" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitor_groups = {
      production = { name = "Production" }
    }
    monitors = {
      web = { name = "Web", type = "HTTP", url = "https://example.com", interval = 300, group = "production", group_id = 0 }
    }
  }

  expect_failures = [var.monitors]
}

run "rejects_an_assignment_with_two_references" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    alert_contacts = {
      oncall = { name = "On-call", type = "email", value = "oncall@example.com" }
    }
    monitors = {
      web = {
        name                    = "Web"
        type                    = "HTTP"
        url                     = "https://example.com"
        interval                = 300
        assigned_alert_contacts = [{ alert_contact = "oncall", alert_contact_id = "1" }]
      }
    }
  }

  expect_failures = [var.monitors]
}

run "rejects_an_assignment_to_an_unknown_contact" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitors = {
      web = {
        name                    = "Web"
        type                    = "HTTP"
        url                     = "https://example.com"
        interval                = 300
        assigned_alert_contacts = [{ integration = "missing" }]
      }
    }
  }

  expect_failures = [var.monitors]
}

run "rejects_a_negative_threshold" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitors = {
      web = {
        name                    = "Web"
        type                    = "HTTP"
        url                     = "https://example.com"
        interval                = 300
        assigned_alert_contacts = [{ alert_contact_id = "1", threshold = -1 }]
      }
    }
  }

  expect_failures = [var.monitors]
}

run "rejects_an_unknown_maintenance_window" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitors = {
      web = { name = "Web", type = "HTTP", url = "https://example.com", interval = 300, maintenance_windows = ["missing"] }
    }
  }

  expect_failures = [var.monitors]
}

run "rejects_both_post_value_forms" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitors = {
      web = {
        name            = "Web"
        type            = "HTTP"
        url             = "https://example.com"
        interval        = 300
        post_value_data = "{}"
        post_value_kv   = { a = "b" }
      }
    }
  }

  expect_failures = [var.monitors]
}

run "rejects_an_unknown_region" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitors = {
      web = { name = "Web", type = "HTTP", url = "https://example.com", interval = 300, region_data = { regions = ["us"] } }
    }
  }

  expect_failures = [var.monitors]
}

################################################################################
# Alert contact and integration validations
################################################################################

run "rejects_a_pro_sms_contact" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    alert_contacts = {
      sms = { name = "SMS", type = "pro_sms", value = "+34600000000" }
    }
  }

  expect_failures = [var.alert_contacts]
}

run "rejects_an_email_contact_without_address" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    alert_contacts = {
      oncall = { name = "On-call", type = "email" }
    }
  }

  expect_failures = [var.alert_contacts]
}

run "rejects_webhook_settings_on_a_slack_integration" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    integrations = {
      slack = { name = "Slack", type = "slack", value = "https://hooks.slack.com/services/T/B/X", send_as_json = true }
    }
  }

  expect_failures = [var.integrations]
}

run "rejects_an_unknown_notification_setting" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    integrations = {
      hook = { name = "Hook", type = "webhook", value = "https://example.com/hook", enable_notifications_for = 5 }
    }
  }

  expect_failures = [var.integrations]
}

################################################################################
# Maintenance window validations
################################################################################

run "rejects_a_weekly_window_without_days" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    maintenance_windows = {
      weekly = { name = "Weekly", interval = "weekly", time = "02:00:00", duration = 60 }
    }
  }

  expect_failures = [var.maintenance_windows]
}

run "rejects_an_invalid_weekday" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    maintenance_windows = {
      weekly = { name = "Weekly", interval = "weekly", time = "02:00:00", duration = 60, days = [0] }
    }
  }

  expect_failures = [var.maintenance_windows]
}

run "accepts_the_last_day_of_the_month" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    maintenance_windows = {
      monthly = { name = "Monthly", interval = "monthly", time = "23:30:00", duration = 30, days = [-1] }
    }
  }

  assert {
    condition     = uptimerobot_maintenance_window.this["monthly"].days == toset([-1])
    error_message = "-1 (last day of the month) must be accepted for monthly windows."
  }
}

run "rejects_a_once_window_without_date" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    maintenance_windows = {
      once = { name = "Once", interval = "once", time = "02:00:00", duration = 60 }
    }
  }

  expect_failures = [var.maintenance_windows]
}

run "rejects_an_invalid_time" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    maintenance_windows = {
      daily = { name = "Daily", interval = "daily", time = "2:00", duration = 60 }
    }
  }

  expect_failures = [var.maintenance_windows]
}

################################################################################
# Status page validations
################################################################################

run "rejects_an_unknown_psp_monitor" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    psps = {
      public = { name = "Status", monitors = ["missing"] }
    }
  }

  expect_failures = [var.psps]
}

run "rejects_explicit_monitors_with_auto_add" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    psps = {
      public = { name = "Status", auto_add_monitors = true, monitor_ids = [1] }
    }
  }

  expect_failures = [var.psps]
}

run "rejects_an_announcement_with_two_pages" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    psps = {
      public = { name = "Status" }
    }
    psp_announcements = {
      news = { psp = "public", psp_id = 1, title = "News", content = "News." }
    }
  }

  expect_failures = [var.psp_announcements]
}

run "rejects_two_pinned_announcements_on_one_page" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    psps = {
      public = { name = "Status" }
    }
    psp_announcements = {
      one = { psp = "public", title = "One", content = "One.", is_pinned = true }
      two = { psp = "public", title = "Two", content = "Two.", is_pinned = true }
    }
  }

  expect_failures = [var.psp_announcements]
}
