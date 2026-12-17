# Minimal configuration: an email alert contact and two HTTP monitors that notify it.
#
# The API key is read from the UPTIMEROBOT_API_KEY environment variable. Use the Main API Key: the
# read-only key cannot create or change anything.

terraform {
  required_providers {
    uptimerobot = {
      source  = "uptimerobot/uptimerobot"
      version = ">= 1.15.0, < 2.0.0"
    }
  }
}

provider "uptimerobot" {}

module "uptimerobot" {
  source = "../.."

  alert_contacts = {
    oncall = {
      name  = "On-call"
      type  = "email"
      value = "oncall@example.com"
    }
  }

  monitors = {
    # type (HTTP) and interval (300 s, the shortest of the Free plan) come from the module defaults,
    # together with SSL checks and reminders and following redirections.
    website = {
      name = "Website"
      url  = "https://www.example.com"

      # Free plan: threshold and recurrence must be 0 (their default).
      assigned_alert_contacts = [
        { alert_contact = "oncall" },
      ]
    }

    api = {
      name = "API health"
      type = "KEYWORD"
      url  = "https://api.example.com/health"

      # Alert when the response body does not contain "ok".
      keyword_type      = "ALERT_NOT_EXISTS"
      keyword_value     = "ok"
      keyword_case_type = "CaseInsensitive"

      assigned_alert_contacts = [
        { alert_contact = "oncall" },
      ]
    }
  }
}

output "monitor_ids" {
  value = module.uptimerobot.monitor_ids
}
