# Every kind of object the module manages, referencing each other by key: monitor groups, alert contacts,
# integrations, maintenance windows, monitors of every type, a public status page and an announcement.
#
# Several settings (threshold and recurrence above 0, 60-second intervals, multi-region checks, custom
# domains, password-protected pages) need a paid UptimeRobot plan.

terraform {
  required_providers {
    uptimerobot = {
      source  = "uptimerobot/uptimerobot"
      version = ">= 1.15.0, < 2.0.0"
    }
  }
}

provider "uptimerobot" {}

variable "slack_webhook_url" {
  description = "Slack incoming webhook URL. It is redacted in plans but stored in the Terraform state."
  type        = string
  sensitive   = true
}

variable "status_page_password" {
  description = "Password of the internal status page."
  type        = string
  sensitive   = true
}

module "uptimerobot" {
  source = "../.."

  monitor_groups = {
    production = { name = "Production" }
    internal   = { name = "Internal" }
  }

  alert_contacts = {
    oncall = {
      name                    = "On-call"
      type                    = "email"
      value                   = "oncall@example.com"
      notification_events     = "up_and_down"
      ssl_expiration_reminder = true
    }
  }

  integrations = {
    slack = {
      name                     = "Slack #alerts"
      type                     = "slack"
      value                    = var.slack_webhook_url
      custom_value             = "#alerts"
      enable_notifications_for = 1 # up and down
    }
    webhook = {
      name                     = "Incident webhook"
      type                     = "webhook"
      value                    = "https://hooks.example.com/uptimerobot"
      enable_notifications_for = 2 # down only
      send_as_json             = true
      post_value               = jsonencode({ monitor = "*monitorFriendlyName*", status = "*alertTypeFriendlyName*" })
    }
  }

  maintenance_windows = {
    sunday_night = {
      name     = "Sunday night deploys"
      interval = "weekly"
      days     = [7] # 1 = Monday ... 7 = Sunday
      time     = "02:00:00"
      duration = 60
    }
  }

  # Values shared by most monitors. Each monitor only states what differs; lists such as
  # assigned_alert_contacts are replaced, not merged, so a monitor with its own list does not get these.
  monitor_defaults = {
    interval = 60
    timeout  = 30
    assigned_alert_contacts = [
      { alert_contact = "oncall" },
    ]
  }

  # Values shared by the status pages.
  psp_defaults = {
    monitor_sort = "status_down_up_paused"
    no_index     = true
  }

  monitors = {
    # HTTPS check (the module defaults add SSL checks, SSL expiry reminders and following redirections)
    # with a domain expiry reminder, notifying email immediately and Slack after 5 minutes, repeating every
    # 30 minutes while the incident lasts.
    website = {
      name                       = "Website"
      url                        = "https://www.example.com"
      group                      = "production"
      tags                       = ["production", "web"]
      custom_fields              = { owner = "web-team" }
      domain_expiration_reminder = true
      config = {
        ssl_expiration_period_days = [30, 14, 7, 1]
      }
      region_data = {
        regions    = ["eu", "na"]
        thresholds = { eu = 1500, na = 2500 }
      }
      response_time_threshold_mode = "manual"
      assigned_alert_contacts = [
        { alert_contact = "oncall" },
        { integration = "slack", threshold = 5, recurrence = 30 },
      ]
      maintenance_windows = ["sunday_night"]
    }

    # API monitor with assertions on the JSON response.
    api = {
      name             = "API status"
      type             = "API"
      url              = "https://api.example.com/status"
      http_method_type = "GET"
      group            = "production"
      tags             = ["production", "api"]
      custom_http_headers = {
        accept = "application/json"
      }
      config = {
        api_assertions = {
          logic = "AND"
          checks = [
            { property = "status_code", comparison = "equals", target = jsonencode(200) },
            { property = "$.status", comparison = "equals", target = jsonencode("ok") },
          ]
        }
      }
      assigned_alert_contacts = [
        { integration = "webhook" },
      ]
      maintenance_windows = ["sunday_night"]
    }

    # TCP port check.
    postgres = {
      name     = "PostgreSQL port"
      type     = "PORT"
      url      = "db.example.com"
      port     = 5432
      interval = 300
      group    = "internal"
    }

    # Ping.
    gateway = {
      name     = "Gateway"
      type     = "PING"
      url      = "203.0.113.10"
      interval = 300
      group    = "internal"
      # No notifications: opt out of the default contacts.
      assigned_alert_contacts = []
    }

    # DNS monitor: alerts when the A record stops resolving to these addresses.
    dns = {
      name     = "DNS www"
      type     = "DNS"
      url      = "www.example.com"
      interval = 300
      config = {
        dns_records = {
          a = ["203.0.113.20"]
        }
      }
    }

    # Heartbeat: the job calls the URL UptimeRobot generates (see the heartbeat_urls output). It alerts when
    # no call arrives within interval + grace_period.
    nightly_backup = {
      name         = "Nightly backup"
      type         = "HEARTBEAT"
      interval     = 86400
      grace_period = 3600
      group        = "internal"
    }
  }

  psps = {
    public = {
      name          = "Example status"
      monitors      = ["website", "api"]
      no_index      = false
      homepage_link = "https://www.example.com"
      custom_domain = "status.example.com" # needs a CNAME to stats.uptimerobot.com
      custom_settings = {
        features = {
          show_bars              = true
          show_uptime_percentage = true
          show_outage_updates    = true
        }
        page = {
          show_monitor_groups = true
        }
      }
    }

    internal = {
      name     = "Internal status"
      monitors = ["postgres", "gateway", "nightly_backup"]
      password = var.status_page_password
    }
  }

  psp_announcements = {
    sunday_maintenance = {
      psp       = "public"
      title     = "Scheduled maintenance"
      content   = "Deployments happen on Sundays between 02:00 and 03:00 UTC."
      type      = "maintenance"
      status    = "published"
      is_pinned = true
    }
  }
}

output "monitor_ids" {
  value = module.uptimerobot.monitor_ids
}

output "psps" {
  value = module.uptimerobot.psps
}

output "heartbeat_urls" {
  value     = module.uptimerobot.heartbeat_urls
  sensitive = true
}
