# monitor_defaults and psp_defaults: a value set on the object wins, the default fills the gaps, and website
# defaults are only applied where UptimeRobot accepts them.

mock_provider "uptimerobot" {
  alias = "mock"

  mock_resource "uptimerobot_monitor" {
    defaults = { id = "500" }
  }
  mock_resource "uptimerobot_psp" {
    defaults = { id = "600" }
  }
  mock_resource "uptimerobot_alert_contact" {
    defaults = { id = "200" }
  }
}

run "module_defaults_fill_a_minimal_website_monitor" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitors = {
      web = { name = "Web", url = "https://example.com" }
    }
  }

  assert {
    condition     = uptimerobot_monitor.this["web"].type == "HTTP" && uptimerobot_monitor.this["web"].interval == 300
    error_message = "type and interval must default to HTTP and 300."
  }

  assert {
    condition = (
      uptimerobot_monitor.this["web"].follow_redirections == true &&
      uptimerobot_monitor.this["web"].check_ssl_errors == true &&
      uptimerobot_monitor.this["web"].ssl_expiration_reminder == true &&
      uptimerobot_monitor.this["web"].domain_expiration_reminder == false
    )
    error_message = "Website defaults must be applied to an HTTPS monitor."
  }
}

run "website_defaults_are_skipped_where_they_are_not_accepted" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitors = {
      plain_http = { name = "Plain", url = "http://example.com" }
      ping       = { name = "Ping", type = "PING", url = "203.0.113.10" }
      heartbeat  = { name = "Job", type = "HEARTBEAT", interval = 3600, grace_period = 300 }
    }
    monitor_defaults = {
      timeout   = 20
      auth_type = "NONE"
    }
  }

  assert {
    condition     = local.monitor_settings["plain_http"].follow_redirections == true && local.monitor_settings["plain_http"].check_ssl_errors == null
    error_message = "An http:// monitor gets follow_redirections but not the SSL flags."
  }

  assert {
    condition = (
      local.monitor_settings["ping"].follow_redirections == null &&
      local.monitor_settings["ping"].check_ssl_errors == null &&
      local.monitor_settings["ping"].auth_type == null &&
      local.monitor_settings["ping"].timeout == 20
    )
    error_message = "A PING monitor must not get HTTP or SSL defaults, but gets the timeout."
  }

  assert {
    condition     = local.monitor_settings["heartbeat"].timeout == null
    error_message = "A HEARTBEAT monitor has no timeout."
  }
}

run "monitor_values_win_over_defaults" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitor_defaults = {
      interval  = 60
      auth_type = "HTTP_BASIC"
    }
    monitors = {
      web = {
        name                    = "Web"
        url                     = "https://example.com"
        interval                = 30
        auth_type               = "NONE"
        ssl_expiration_reminder = false
      }
      other = { name = "Other", url = "https://example.org" }
    }
  }

  assert {
    condition = (
      uptimerobot_monitor.this["web"].interval == 30 &&
      uptimerobot_monitor.this["web"].auth_type == "NONE" &&
      uptimerobot_monitor.this["web"].ssl_expiration_reminder == false
    )
    error_message = "Values set on the monitor must win over the defaults."
  }

  assert {
    condition     = uptimerobot_monitor.this["other"].interval == 60 && uptimerobot_monitor.this["other"].auth_type == "HTTP_BASIC"
    error_message = "A monitor without its own values must take monitor_defaults."
  }
}

run "default_alert_contacts_are_replaced_not_merged" {
  command = apply
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    alert_contacts = {
      oncall = { name = "On-call", type = "email", value = "oncall@example.com" }
    }
    monitor_defaults = {
      assigned_alert_contacts = [{ alert_contact = "oncall" }, { alert_contact_id = "111" }]
    }
    monitors = {
      inherits = { name = "Inherits", url = "https://example.com" }
      replaces = { name = "Replaces", url = "https://example.org", assigned_alert_contacts = [{ alert_contact_id = "222", threshold = 5, recurrence = 15 }] }
      opts_out = { name = "Opts out", url = "https://example.net", assigned_alert_contacts = [] }
    }
  }

  assert {
    condition     = toset([for c in uptimerobot_monitor.this["inherits"].assigned_alert_contacts : c.alert_contact_id]) == toset(["200", "111"])
    error_message = "A monitor without assigned_alert_contacts must take the default ones, resolved by key."
  }

  assert {
    condition     = [for c in uptimerobot_monitor.this["replaces"].assigned_alert_contacts : c.alert_contact_id] == ["222"]
    error_message = "A monitor with its own assigned_alert_contacts must replace the default ones."
  }

  assert {
    condition     = length(uptimerobot_monitor.this["opts_out"].assigned_alert_contacts) == 0
    error_message = "An empty list must opt out of the default contacts."
  }
}

run "psp_defaults_fill_the_gaps" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    psp_defaults = {
      no_index        = true
      hide_url_links  = false
      custom_settings = { page = { theme = "dark", layout = "logo_on_left" } }
    }
    psps = {
      default = { name = "Default" }
      custom  = { name = "Custom", no_index = false, custom_settings = { page = { theme = "light" } } }
    }
  }

  assert {
    condition = (
      uptimerobot_psp.this["default"].no_index == true &&
      uptimerobot_psp.this["default"].hide_url_links == false &&
      uptimerobot_psp.this["default"].custom_settings.page.layout == "logo_on_left"
    )
    error_message = "A status page without its own values must take psp_defaults."
  }

  assert {
    condition     = uptimerobot_psp.this["custom"].no_index == false && uptimerobot_psp.this["custom"].custom_settings.page.theme == "light"
    error_message = "Values set on the status page must win over psp_defaults."
  }
}

run "rejects_an_invalid_default_type" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitor_defaults = { type = "http" }
  }

  expect_failures = [var.monitor_defaults]
}

run "rejects_a_default_contact_with_an_unknown_key" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitor_defaults = { assigned_alert_contacts = [{ integration = "missing" }] }
  }

  expect_failures = [var.monitor_defaults]
}

run "heartbeat_type_from_the_defaults_must_not_have_an_url" {
  command = plan
  providers = {
    uptimerobot = uptimerobot.mock
  }

  variables {
    monitor_defaults = { type = "HEARTBEAT" }
    monitors = {
      job = { name = "Job", url = "https://example.com" }
    }
  }

  expect_failures = [var.monitors]
}
