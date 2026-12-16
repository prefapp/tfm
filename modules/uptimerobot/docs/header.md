# **UptimeRobot Monitoring Terraform Module**

## Overview

This module manages the monitoring setup of an [UptimeRobot](https://uptimerobot.com) account as code: monitors of every type (HTTP, keyword, ping, port, heartbeat, DNS, API and UDP), the monitor groups they belong to, the alert contacts and integrations they notify, the maintenance windows that silence them, and the public status pages and announcements that publish their state.

Every object is declared in a map indexed by a key of your choice, and objects reference each other by those keys: a monitor names its group, its alert contacts, its integrations and its maintenance windows; a status page names its monitors; an announcement names its status page. The module resolves the keys to the numeric IDs that UptimeRobot expects, so a configuration never contains IDs of objects it manages. Objects managed elsewhere, such as Pro SMS contacts, which the public API cannot create, are referenced by ID instead.

The module is a composite module: one call, one Terraform state, the whole setup of a team or of a whole account. It is just as usable for a single service (a few monitors and the contacts they notify) as for adopting an existing account object by object, because most attributes left unset are not managed (see *Unset attributes* below). It works with the Free plan; settings that need a paid plan are noted in the input descriptions.

## Key Features

- **Every monitor type**: HTTP, KEYWORD, PING, PORT, HEARTBEAT, DNS, API (with JSON assertions) and UDP, including multi-region checks, slow response thresholds, SSL and domain expiry reminders, custom headers and bodies, tags and custom fields.
- **References by key**: monitors, groups, alert contacts, integrations, maintenance windows, status pages and announcements reference each other by the keys of the input maps, and the plan fails early when a key does not exist.
- **Defaults**: `monitor_defaults` and `psp_defaults` hold the values shared by most objects, so each monitor or status page only states what differs. The module itself defaults to HTTPS website checks: HTTP type, 5-minute interval, SSL checks and reminders, and following redirections.
- **Notification policies**: each monitor assigns alert contacts and integrations with their own delay (`threshold`) and repeat interval (`recurrence`).
- **Status pages**: public status pages with their monitors, custom domain, branding, password protection and pinned announcements.
- **Progressive adoption**: most unset attributes keep their remote value, so existing objects can be imported and described progressively. The few attributes with provider defaults are documented below.
- **Fails closed**: enums, formats, mutually exclusive settings and cross references are validated at plan time, and the provider adds its own type-specific validation.

## Prerequisites

- An UptimeRobot account and its **Main API Key** (My Settings → API Settings). The read-only key is enough to plan, but not to apply.
- The module does not configure the `uptimerobot` provider: configure it in the caller, or set `UPTIMEROBOT_API_KEY` in the environment.

## Basic Usage

### Monitors that notify an email contact

```hcl
module "uptimerobot" {
  source = "git::https://github.com/prefapp/tfm.git//modules/uptimerobot?ref=uptimerobot-v0.1.0"

  alert_contacts = {
    oncall = { name = "On-call", type = "email", value = "oncall@example.com" }
  }

  monitors = {
    website = {
      name                    = "Website"
      url                     = "https://www.example.com"
      assigned_alert_contacts = [{ alert_contact = "oncall" }]
    }
  }
}
```

### Groups, Slack, a maintenance window and a status page

```hcl
module "uptimerobot" {
  source = "git::https://github.com/prefapp/tfm.git//modules/uptimerobot?ref=uptimerobot-v0.1.0"

  monitor_groups = {
    production = { name = "Production" }
  }

  integrations = {
    slack = { name = "Slack #alerts", type = "slack", value = var.slack_webhook_url, custom_value = "#alerts" }
  }

  maintenance_windows = {
    sunday = { name = "Sunday deploys", interval = "weekly", days = [7], time = "02:00:00", duration = 60 }
  }

  monitors = {
    api = {
      name                = "API"
      type                = "HTTP"
      url                 = "https://api.example.com/health"
      interval            = 60
      group               = "production"
      tags                = ["production", "api"]
      maintenance_windows = ["sunday"]
      assigned_alert_contacts = [
        { integration = "slack", threshold = 5, recurrence = 30 },
        { alert_contact_id = "1234567" }, # a Pro SMS contact, managed in the dashboard
      ]
    }
  }

  psps = {
    public = { name = "Example status", monitors = ["api"], custom_domain = "status.example.com" }
  }
}
```

### YAML values

The inputs are plain maps and objects, so they can be written as YAML or JSON values by any tool that generates a `terraform.tfvars.json`:

```yaml
monitor_groups:
  production:
    name: Production
alert_contacts:
  oncall:
    name: On-call
    type: email
    value: oncall@example.com
monitor_defaults:
  interval: 60
  assigned_alert_contacts:
    - alert_contact: oncall
monitors:
  website: { name: Website, url: "https://www.example.com", group: production, tags: [production, web] }
  api: { name: API, url: "https://api.example.com/health", group: production, interval: 30 }
```
