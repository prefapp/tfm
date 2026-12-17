<!-- BEGIN_TF_DOCS -->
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

## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.10.0 |
| <a name="requirement_uptimerobot"></a> [uptimerobot](#requirement\_uptimerobot) | >= 1.15.0, < 2.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_uptimerobot"></a> [uptimerobot](#provider\_uptimerobot) | >= 1.15.0, < 2.0.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [uptimerobot_alert_contact.this](https://registry.terraform.io/providers/uptimerobot/uptimerobot/latest/docs/resources/alert_contact) | resource |
| [uptimerobot_integration.this](https://registry.terraform.io/providers/uptimerobot/uptimerobot/latest/docs/resources/integration) | resource |
| [uptimerobot_maintenance_window.this](https://registry.terraform.io/providers/uptimerobot/uptimerobot/latest/docs/resources/maintenance_window) | resource |
| [uptimerobot_monitor.this](https://registry.terraform.io/providers/uptimerobot/uptimerobot/latest/docs/resources/monitor) | resource |
| [uptimerobot_monitor_group.this](https://registry.terraform.io/providers/uptimerobot/uptimerobot/latest/docs/resources/monitor_group) | resource |
| [uptimerobot_psp.this](https://registry.terraform.io/providers/uptimerobot/uptimerobot/latest/docs/resources/psp) | resource |
| [uptimerobot_psp_announcement.this](https://registry.terraform.io/providers/uptimerobot/uptimerobot/latest/docs/resources/psp_announcement) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_alert_contacts"></a> [alert\_contacts](#input\_alert\_contacts) | Personal alert contacts of the account owner of the API key, indexed by a key of your choice. Monitors of<br/>this module reference them by that key in `assigned_alert_contacts[*].alert_contact`. Only `email`,<br/>`mobile_app_ios` and `mobile_app_android` can be managed: Pro SMS and voice contacts need a phone<br/>verification in the dashboard, so reference them by ID with `alert_contact_id`. Slack, webhooks, PagerDuty<br/>and other third-party channels are `integrations`, not alert contacts. | <pre>map(object({<br/>    name                       = string<br/>    type                       = string<br/>    value                      = optional(string)<br/>    notification_events        = optional(string)<br/>    ssl_expiration_reminder    = optional(bool)<br/>    is_active                  = optional(bool)<br/>    push_token                 = optional(string)<br/>    one_signal_user_id         = optional(string)<br/>    one_signal_subscription_id = optional(string)<br/>    device_fingerprint         = optional(string)<br/>    android_push_up_channel    = optional(string)<br/>    android_push_down_channel  = optional(string)<br/>  }))</pre> | `{}` | no |
| <a name="input_integrations"></a> [integrations](#input\_integrations) | Integrations (Slack, webhook, PagerDuty, Microsoft Teams, Google Chat...) indexed by a key of your choice.<br/>Monitors of this module reference them by that key in `assigned_alert_contacts[*].integration`. `value` is<br/>usually a secret, such as a webhook URL: it is redacted in plans but stored in the Terraform state.<br/>`enable_notifications_for` is 1 for up and down, 2 for down only, 3 for up only and 4 for none. | <pre>map(object({<br/>    name                     = string<br/>    type                     = string<br/>    value                    = string<br/>    enable_notifications_for = optional(number, 1)<br/>    ssl_expiration_reminder  = optional(bool, false)<br/>    custom_value             = optional(string)<br/>    # Webhook<br/>    post_value              = optional(string)<br/>    send_as_json            = optional(bool)<br/>    send_as_post_parameters = optional(bool)<br/>    send_as_query_string    = optional(bool)<br/>    custom_headers          = optional(map(string))<br/>    # PagerDuty<br/>    location     = optional(string)<br/>    auto_resolve = optional(bool)<br/>    # Pushover<br/>    priority = optional(string)<br/>  }))</pre> | `{}` | no |
| <a name="input_maintenance_windows"></a> [maintenance\_windows](#input\_maintenance\_windows) | Maintenance windows indexed by a key of your choice. Monitors of this module join a window by listing its<br/>key in `maintenance_windows`; that is the preferred way to assign monitors, because the monitor then owns the<br/>assignment. `monitor_ids` is for monitors managed outside this module and must not list monitors of this<br/>module. `days` is only used by weekly (1=Monday..7=Sunday) and monthly (1..31, or -1 for the last day)<br/>windows, `date` (YYYY-MM-DD) by `once` windows, `time` is HH:mm:ss and `duration` is in minutes. | <pre>map(object({<br/>    name              = string<br/>    interval          = string<br/>    time              = string<br/>    duration          = number<br/>    date              = optional(string)<br/>    days              = optional(set(number))<br/>    auto_add_monitors = optional(bool)<br/>    monitor_ids       = optional(set(number))<br/>  }))</pre> | `{}` | no |
| <a name="input_monitor_defaults"></a> [monitor\_defaults](#input\_monitor\_defaults) | Values used by every monitor that does not set the attribute itself. A monitor value always wins, and<br/>lists and objects (`assigned_alert_contacts`, `region_data`, `tags`...) are replaced, not merged: set<br/>`assigned_alert_contacts = []` on a monitor to opt out of the default contacts.<br/><br/>The module defaults are the usual choice for website monitoring: `type = "HTTP"`, `interval = 300` (the<br/>shortest interval of the Free plan), `follow_redirections = true`, `check_ssl_errors = true`,<br/>`ssl_expiration_reminder = true` and `domain_expiration_reminder = false`. Defaults are only applied where<br/>UptimeRobot accepts the attribute: `follow_redirections`, `http_method_type`, `auth_type` and<br/>`success_http_response_codes` on HTTP, KEYWORD and API monitors, and the two SSL flags on those types with<br/>an https:// URL. Other monitors leave them unset. | <pre>object({<br/>    type                         = optional(string, "HTTP")<br/>    interval                     = optional(number, 300)<br/>    timeout                      = optional(number)<br/>    follow_redirections          = optional(bool, true)<br/>    check_ssl_errors             = optional(bool, true)<br/>    ssl_expiration_reminder      = optional(bool, true)<br/>    domain_expiration_reminder   = optional(bool, false)<br/>    auth_type                    = optional(string)<br/>    http_method_type             = optional(string)<br/>    success_http_response_codes  = optional(set(string))<br/>    tags                         = optional(set(string))<br/>    regional_data                = optional(string)<br/>    response_time_threshold_mode = optional(string)<br/>    region_data = optional(object({<br/>      auto_select = optional(bool)<br/>      regions     = optional(set(string))<br/>      thresholds  = optional(map(number))<br/>    }))<br/>    assigned_alert_contacts = optional(list(object({<br/>      alert_contact    = optional(string)<br/>      integration      = optional(string)<br/>      alert_contact_id = optional(string)<br/>      threshold        = optional(number, 0)<br/>      recurrence       = optional(number, 0)<br/>    })))<br/>  })</pre> | `{}` | no |
| <a name="input_monitor_groups"></a> [monitor\_groups](#input\_monitor\_groups) | Monitor groups managed by this module, indexed by a key of your choice. Monitors of this module<br/>reference a group by that key in `group`. Destroying a group does not destroy its monitors: UptimeRobot<br/>moves them to the group whose ID is `monitors_new_group_id`, or to the default group when it is not set. | <pre>map(object({<br/>    name                  = string<br/>    monitors_new_group_id = optional(number)<br/>  }))</pre> | `{}` | no |
| <a name="input_monitors"></a> [monitors](#input\_monitors) | Monitors indexed by a key of your choice. Attribute names follow the `uptimerobot_monitor` resource, except<br/>for references to other objects of this module, made by key:<br/><br/>- `group`: key of `monitor_groups`. Use `group_id` instead for a group managed elsewhere (0 is the default group).<br/>- `assigned_alert_contacts`: each item sets exactly one of `alert_contact` (key of `alert_contacts`),<br/>  `integration` (key of `integrations`) or `alert_contact_id` (ID of a contact or integration managed<br/>  elsewhere, such as a Pro SMS contact). `threshold` is the delay in minutes before the first notification<br/>  and `recurrence` the repeat interval in minutes; both must be 0 on the Free plan.<br/>- `maintenance_windows`: keys of `maintenance_windows`. Use `maintenance_window_ids` for windows managed elsewhere.<br/><br/>`type`, `interval` and the attributes listed in `monitor_defaults` fall back to `monitor_defaults` when<br/>they are unset; set them on a monitor only where it differs. Most other optional attributes left unset are<br/>not managed and keep their remote value; an empty list or map clears it. | <pre>map(object({<br/>    name     = string<br/>    type     = optional(string)<br/>    interval = optional(number)<br/>    url      = optional(string)<br/>    timeout  = optional(number)<br/><br/>    group    = optional(string)<br/>    group_id = optional(number)<br/><br/>    tags          = optional(set(string))<br/>    custom_fields = optional(map(string))<br/>    is_paused     = optional(bool)<br/><br/>    assigned_alert_contacts = optional(list(object({<br/>      alert_contact    = optional(string)<br/>      integration      = optional(string)<br/>      alert_contact_id = optional(string)<br/>      threshold        = optional(number, 0)<br/>      recurrence       = optional(number, 0)<br/>    })))<br/><br/>    maintenance_windows    = optional(set(string))<br/>    maintenance_window_ids = optional(set(number))<br/><br/>    # HTTP, KEYWORD and API<br/>    http_method_type            = optional(string)<br/>    auth_type                   = optional(string)<br/>    http_username               = optional(string)<br/>    http_password               = optional(string)<br/>    custom_http_headers         = optional(map(string))<br/>    follow_redirections         = optional(bool)<br/>    success_http_response_codes = optional(set(string))<br/>    post_value_data             = optional(string)<br/>    post_value_kv               = optional(map(string))<br/>    ssl_expiration_reminder     = optional(bool)<br/>    check_ssl_errors            = optional(bool)<br/>    domain_expiration_reminder  = optional(bool)<br/><br/>    # KEYWORD<br/>    keyword_type      = optional(string)<br/>    keyword_value     = optional(string)<br/>    keyword_case_type = optional(string)<br/><br/>    # PORT and UDP<br/>    port                 = optional(number)<br/>    port_alert_condition = optional(string)<br/><br/>    # HEARTBEAT<br/>    grace_period = optional(number)<br/><br/>    # Regions and slow response alerts<br/>    regional_data = optional(string)<br/>    region_data = optional(object({<br/>      auto_select = optional(bool)<br/>      regions     = optional(set(string))<br/>      thresholds  = optional(map(number))<br/>    }))<br/>    response_time_threshold      = optional(number)<br/>    response_time_threshold_mode = optional(string)<br/><br/>    config = optional(object({<br/>      ssl_expiration_period_days = optional(set(number))<br/>      ip_version                 = optional(string)<br/>      application_error_retries  = optional(number)<br/>      dns_records = optional(object({<br/>        a      = optional(set(string))<br/>        aaaa   = optional(set(string))<br/>        cname  = optional(set(string))<br/>        dnskey = optional(set(string))<br/>        ds     = optional(set(string))<br/>        mx     = optional(set(string))<br/>        ns     = optional(set(string))<br/>        nsec   = optional(set(string))<br/>        nsec3  = optional(set(string))<br/>        ptr    = optional(set(string))<br/>        soa    = optional(set(string))<br/>        spf    = optional(set(string))<br/>        srv    = optional(set(string))<br/>        txt    = optional(set(string))<br/>      }))<br/>      api_assertions = optional(object({<br/>        logic = optional(string)<br/>        checks = optional(list(object({<br/>          property   = string<br/>          comparison = string<br/>          target     = optional(string)<br/>        })))<br/>      }))<br/>      udp = optional(object({<br/>        packet_loss_threshold = optional(number)<br/>        payload               = optional(string)<br/>      }))<br/>    }))<br/>  }))</pre> | `{}` | no |
| <a name="input_psp_announcements"></a> [psp\_announcements](#input\_psp\_announcements) | Announcements of public status pages, indexed by a key of your choice. Each one sets exactly one of `psp`<br/>(key of `psps`) or `psp_id` (ID of a page managed elsewhere). `status` is offline, pending, published or<br/>archived; `type` is info, maintenance or issue; `start_date` and `end_date` are RFC3339 timestamps. Leave<br/>`is_pinned` unset to leave the pinned announcement of the page unmanaged. | <pre>map(object({<br/>    psp        = optional(string)<br/>    psp_id     = optional(number)<br/>    title      = string<br/>    content    = string<br/>    status     = optional(string)<br/>    type       = optional(string)<br/>    start_date = optional(string)<br/>    end_date   = optional(string)<br/>    is_pinned  = optional(bool)<br/>  }))</pre> | `{}` | no |
| <a name="input_psp_defaults"></a> [psp\_defaults](#input\_psp\_defaults) | Values used by every public status page that does not set the attribute itself. A page value always wins,<br/>and `custom_settings` is replaced as a whole, not merged. There are no module defaults: an attribute set<br/>in neither place is left unmanaged. | <pre>object({<br/>    monitor_sort                   = optional(string)<br/>    no_index                       = optional(bool)<br/>    hide_url_links                 = optional(bool)<br/>    subscription                   = optional(bool)<br/>    show_cookie_bar                = optional(bool)<br/>    share_analytics_consent        = optional(bool)<br/>    use_small_cookie_consent_modal = optional(bool)<br/>    custom_settings = optional(object({<br/>      colors = optional(object({<br/>        link = optional(string)<br/>        main = optional(string)<br/>        text = optional(string)<br/>      }))<br/>      features = optional(object({<br/>        enable_details_page    = optional(bool)<br/>        enable_floating_status = optional(bool)<br/>        hide_paused_monitors   = optional(bool)<br/>        show_bars              = optional(bool)<br/>        show_monitor_url       = optional(bool)<br/>        show_outage_details    = optional(bool)<br/>        show_outage_updates    = optional(bool)<br/>        show_overall_uptime    = optional(bool)<br/>        show_uptime_percentage = optional(bool)<br/>      }))<br/>      font = optional(object({<br/>        family = optional(string)<br/>      }))<br/>      page = optional(object({<br/>        density             = optional(string)<br/>        layout              = optional(string)<br/>        show_monitor_groups = optional(bool)<br/>        theme               = optional(string)<br/>      }))<br/>    }))<br/>  })</pre> | `{}` | no |
| <a name="input_psps"></a> [psps](#input\_psps) | Public status pages indexed by a key of your choice. `monitors` lists keys of `monitors` shown on the page;<br/>`monitor_ids` lists IDs of monitors managed elsewhere, and `tag_ids` adds every monitor with those tags.<br/>Set `auto_add_monitors = true` to show every current and future monitor instead. `password` is stored in<br/>the Terraform state. `icon` and `logo` are paths to local files on the machine that runs Terraform. | <pre>map(object({<br/>    name                           = string<br/>    monitors                       = optional(set(string))<br/>    monitor_ids                    = optional(set(number))<br/>    tag_ids                        = optional(set(number))<br/>    auto_add_monitors              = optional(bool)<br/>    monitor_sort                   = optional(string)<br/>    custom_domain                  = optional(string)<br/>    homepage_link                  = optional(string)<br/>    ga_code                        = optional(string)<br/>    icon                           = optional(string)<br/>    logo                           = optional(string)<br/>    password                       = optional(string)<br/>    status                         = optional(string)<br/>    subscription                   = optional(bool)<br/>    hide_url_links                 = optional(bool)<br/>    no_index                       = optional(bool)<br/>    show_cookie_bar                = optional(bool)<br/>    share_analytics_consent        = optional(bool)<br/>    use_small_cookie_consent_modal = optional(bool)<br/>    custom_settings = optional(object({<br/>      colors = optional(object({<br/>        link = optional(string)<br/>        main = optional(string)<br/>        text = optional(string)<br/>      }))<br/>      features = optional(object({<br/>        enable_details_page    = optional(bool)<br/>        enable_floating_status = optional(bool)<br/>        hide_paused_monitors   = optional(bool)<br/>        show_bars              = optional(bool)<br/>        show_monitor_url       = optional(bool)<br/>        show_outage_details    = optional(bool)<br/>        show_outage_updates    = optional(bool)<br/>        show_overall_uptime    = optional(bool)<br/>        show_uptime_percentage = optional(bool)<br/>      }))<br/>      font = optional(object({<br/>        family = optional(string)<br/>      }))<br/>      page = optional(object({<br/>        density             = optional(string)<br/>        layout              = optional(string)<br/>        show_monitor_groups = optional(bool)<br/>        theme               = optional(string)<br/>      }))<br/>    }))<br/>  }))</pre> | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_alert_contact_ids"></a> [alert\_contact\_ids](#output\_alert\_contact\_ids) | IDs of the alert contacts, indexed by the keys of alert\_contacts. Use them as alert\_contact\_id in monitors managed elsewhere. |
| <a name="output_heartbeat_urls"></a> [heartbeat\_urls](#output\_heartbeat\_urls) | URLs that HEARTBEAT monitors expect to be called, indexed by the keys of monitors. Anyone who knows one can report the job as alive, so they are sensitive. |
| <a name="output_integration_ids"></a> [integration\_ids](#output\_integration\_ids) | IDs of the integrations, indexed by the keys of integrations. Use them as alert\_contact\_id in monitors managed elsewhere. |
| <a name="output_maintenance_window_ids"></a> [maintenance\_window\_ids](#output\_maintenance\_window\_ids) | IDs of the maintenance windows, indexed by the keys of maintenance\_windows. |
| <a name="output_monitor_group_ids"></a> [monitor\_group\_ids](#output\_monitor\_group\_ids) | IDs of the monitor groups, indexed by the keys of monitor\_groups. |
| <a name="output_monitor_ids"></a> [monitor\_ids](#output\_monitor\_ids) | IDs of the monitors, indexed by the keys of monitors. |
| <a name="output_monitors"></a> [monitors](#output\_monitors) | Monitors indexed by the keys of monitors. url is null for HEARTBEAT monitors: see heartbeat\_urls. |
| <a name="output_psp_announcement_ids"></a> [psp\_announcement\_ids](#output\_psp\_announcement\_ids) | IDs of the public status page announcements, indexed by the keys of psp\_announcements. |
| <a name="output_psp_ids"></a> [psp\_ids](#output\_psp\_ids) | IDs of the public status pages, indexed by the keys of psps. |
| <a name="output_psps"></a> [psps](#output\_psps) | Public status pages indexed by the keys of psps. url\_key is the identifier in https://stats.uptimerobot.com/<url\_key>. |

## Defaults and unset attributes

Every monitor attribute listed in `monitor_defaults`, and every status page attribute listed in `psp_defaults`, takes the value of the object when it is set and the default otherwise. Write only what differs:

```yaml
monitor_defaults:
  interval: 60
  assigned_alert_contacts:
    - integration: slack
monitors:
  web:     { name: "Web", url: "https://www.example.com" }                         # every default
  api:     { name: "API", url: "https://api.example.com/health", interval: 30 }    # its own interval
  partner: { name: "Partner", url: "https://partner.example.com", assigned_alert_contacts: [] }  # no contacts
```

- **Module defaults**: `type = "HTTP"`, `interval = 300`, `follow_redirections = true`, `check_ssl_errors = true`, `ssl_expiration_reminder = true` and `domain_expiration_reminder = false`. They are only applied where UptimeRobot accepts them: the HTTP settings on HTTP, KEYWORD and API monitors, and the SSL flags on those monitors when the URL is https://. `monitor_defaults` replaces them; set an attribute on a monitor to override both.
- **Lists and objects are replaced, not merged**: a monitor that sets `assigned_alert_contacts`, `region_data` or `tags` does not get the default ones, and a status page that sets `custom_settings` does not get the default settings.
- **Provider defaults**: `auth_type` (`HTTP_BASIC`), `check_ssl_errors`, `ssl_expiration_reminder`, `domain_expiration_reminder` and `follow_redirections` (all `false`) have a default in the provider that applies when the module sends nothing. The module defaults above cover them, except `auth_type`: when adopting monitors whose authentication type is `NONE`, set it in `monitor_defaults` or on the monitor, or the first apply changes it.
- **Most other attributes are not managed when unset**: the provider keeps whatever UptimeRobot has and never corrects their drift. Set them to manage them. An empty list or map is not the same as an unset one: `maintenance_windows = []`, `tags = []` or `custom_fields = {}` clear the remote value.
- **`assigned_alert_contacts` after an import**: the import reads the current assignments into the state, so leaving the input unset plans to remove them. The provider omits a `null` list from the update request, so UptimeRobot keeps the assignments, but the plan is not clean: describe the assignments of an adopted monitor.
- **Status pages**: `custom_settings` and `monitor_sort` are not read back on import in every case. Set `custom_settings` to the current values, and leave `monitor_sort` unset unless you want to change it.

## Import

Objects created in the dashboard or through the API can be adopted. Describe the object under the key you want, then import it **before the first apply**, or the apply creates a duplicate. With a module call named `uptimerobot` (omit the `module.uptimerobot.` prefix when the module is the root module):

| Object | Terraform address | Import ID | Where to find the ID |
|--------|-------------------|-----------|----------------------|
| Monitor group | `module.uptimerobot.uptimerobot_monitor_group.this["<key>"]` | `<group_id>` | `GET /v3/monitor-groups` |
| Alert contact | `module.uptimerobot.uptimerobot_alert_contact.this["<key>"]` | `<alert_contact_id>` | `GET /v3/user/alert-contacts` |
| Integration | `module.uptimerobot.uptimerobot_integration.this["<key>"]` | `<integration_id>` | `GET /v3/integrations` |
| Maintenance window | `module.uptimerobot.uptimerobot_maintenance_window.this["<key>"]` | `<maintenance_window_id>` | `GET /v3/maintenance-windows` |
| Monitor | `module.uptimerobot.uptimerobot_monitor.this["<key>"]` | `<monitor_id>` | `GET /v3/monitors`, or the dashboard URL of the monitor |
| Public status page | `module.uptimerobot.uptimerobot_psp.this["<key>"]` | `<psp_id>` | `GET /v3/psps` |
| Announcement | `module.uptimerobot.uptimerobot_psp_announcement.this["<key>"]` | `<psp_id>:<announcement_id>` | `GET /v3/psps/<psp_id>/announcements` |

The API is `https://api.uptimerobot.com/v3`, authenticated with `Authorization: Bearer <api_key>`; the read-only key is enough to list. With Terraform 1.5 or later, prefer `import` blocks in the root module to `terraform import`, so the imports are reviewed in the plan:

```hcl
import {
  to = module.uptimerobot.uptimerobot_monitor.this["website"]
  id = "800123456"
}
```

After importing, adjust the inputs until `terraform plan` shows no change (see *Unset attributes* above for the attributes that always need a value). Some values are not returned by the API and therefore cannot be imported: the passwords of monitors (`http_password`) and status pages (`password`), the push identity of mobile contacts (`one_signal_user_id`, `device_fingerprint`) and the `icon` and `logo` files of status pages. Setting them after an import is an in-place update.

Pro SMS and voice contacts and the contacts of other members of the organisation cannot be managed: reference them in `assigned_alert_contacts` with `alert_contact_id`. The `uptimerobot_all_alert_contacts` data source lists their IDs.

## Delete behaviour

Removing an entry from an input map destroys the corresponding object in UptimeRobot. Each destroy affects only that object, with these consequences:

- **Monitor**: deleted together with its uptime history, response times and incident log. It cannot be recovered. Pause it with `is_paused = true` to stop checks while keeping the history.
- **Monitor group**: its monitors are not deleted. UptimeRobot moves them to the group whose ID is `monitors_new_group_id`, or to the default group. A group still referenced by a monitor of this module cannot be removed: the plan fails.
- **Alert contact or integration**: it stops being notified by every monitor, including monitors managed elsewhere.
- **Maintenance window**: its monitors stop being silenced at those times.
- **Public status page**: its URL stops working, and a `custom_domain` CNAME pointing at it is left dangling.
- **Announcement**: it disappears from the status page.

**Renaming a key is a delete and a create**: the old object is destroyed and a new one is created, which for a monitor loses its history. Rename keys with a `moved` block in the root module or with `terraform state mv`:

```hcl
moved {
  from = module.uptimerobot.uptimerobot_monitor.this["web"]
  to   = module.uptimerobot.uptimerobot_monitor.this["website"]
}
```

## Lifecycle and Security Notes

- **Secrets are stored in the state**: integration `value` (webhook URLs, tokens), alert contact `value` (email addresses), monitor `http_password` and status page `password` are redacted in plans but stored in plain text in the Terraform state. Use an encrypted backend with restricted access. The `heartbeat_urls` output is sensitive, because anyone who knows the URL can report a job as alive.
- **One owner per object**: an object must be managed by a single module call. Two states managing the same monitor or status page overwrite each other on every apply.
- **Maintenance windows are assigned from the monitor side**: list the window in `monitors[*].maintenance_windows`. Keep the `monitor_ids` of a window for monitors managed elsewhere: listing a monitor of this module there too makes the window and the monitor fight over the assignment.
- **Status pages and `auto_add_monitors`**: with `auto_add_monitors = true` the page shows every current and future monitor of the account, and `monitors` and `monitor_ids` must be empty.
- **Plan limits are enforced by UptimeRobot at apply time**: on the Free plan, `interval` must be at least 300 seconds and `threshold` and `recurrence` must be 0; multi-region checks, custom domains and password-protected pages need a paid plan.
- **`icon` and `logo` are local file paths** on the machine that runs Terraform. In an automated runner without those files, leave them unset: the current images are kept.
- **Names and URLs** are plain text: do not write HTML entities such as `&amp;`.
- **Provider version**: the module requires `uptimerobot/uptimerobot` `>= 1.15.0, < 2.0.0`. A `2.0.0` release was briefly published and then withdrawn by the provider maintainers: keep the upper bound and tell dependency update tools to ignore it.
- The repository does not commit `.terraform.lock.hcl`.

## Examples

For detailed examples, refer to the [module examples](https://github.com/prefapp/tfm/tree/main/modules/uptimerobot/_examples):

- [Basic](https://github.com/prefapp/tfm/tree/main/modules/uptimerobot/_examples/basic) - An email alert contact and two monitors that notify it, within the Free plan limits.
- [Complete](https://github.com/prefapp/tfm/tree/main/modules/uptimerobot/_examples/complete) - Every object the module manages: groups, alert contacts, Slack and webhook integrations, a maintenance window, monitors of every type, public and password-protected status pages and a pinned announcement.
- [Adopt existing](https://github.com/prefapp/tfm/tree/main/modules/uptimerobot/_examples/adopt-existing) - Importing objects created in the dashboard with `import` blocks.

## Resources

- **UptimeRobot**: [https://uptimerobot.com](https://uptimerobot.com)
- **UptimeRobot API v3**: [https://uptimerobot.com/api/v3/](https://uptimerobot.com/api/v3/)
- **UptimeRobot Terraform Provider**: [https://registry.terraform.io/providers/uptimerobot/uptimerobot/latest/docs](https://registry.terraform.io/providers/uptimerobot/uptimerobot/latest/docs)
- **Provider source**: [https://github.com/uptimerobot/terraform-provider-uptimerobot](https://github.com/uptimerobot/terraform-provider-uptimerobot)

## Support

For issues, questions, or contributions related to this module, please visit the [repository's issue tracker](https://github.com/prefapp/tfm/issues).
<!-- END_TF_DOCS -->