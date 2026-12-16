################################################################################
# Monitor groups
################################################################################

variable "monitor_groups" {
  description = <<-EOT
    Monitor groups managed by this module, indexed by a key of your choice. Monitors of this module
    reference a group by that key in `group`. Destroying a group does not destroy its monitors: UptimeRobot
    moves them to the group whose ID is `monitors_new_group_id`, or to the default group when it is not set.
  EOT
  type = map(object({
    name                  = string
    monitors_new_group_id = optional(number)
  }))
  default  = {}
  nullable = false

  validation {
    condition     = alltrue([for group in values(var.monitor_groups) : trimspace(group.name) != ""])
    error_message = "monitor_groups: name must not be empty."
  }
}

################################################################################
# Alert contacts
################################################################################

variable "alert_contacts" {
  description = <<-EOT
    Personal alert contacts of the account owner of the API key, indexed by a key of your choice. Monitors of
    this module reference them by that key in `assigned_alert_contacts[*].alert_contact`. Only `email`,
    `mobile_app_ios` and `mobile_app_android` can be managed: Pro SMS and voice contacts need a phone
    verification in the dashboard, so reference them by ID with `alert_contact_id`. Slack, webhooks, PagerDuty
    and other third-party channels are `integrations`, not alert contacts.
  EOT
  type = map(object({
    name                       = string
    type                       = string
    value                      = optional(string)
    notification_events        = optional(string)
    ssl_expiration_reminder    = optional(bool)
    is_active                  = optional(bool)
    push_token                 = optional(string)
    one_signal_user_id         = optional(string)
    one_signal_subscription_id = optional(string)
    device_fingerprint         = optional(string)
    android_push_up_channel    = optional(string)
    android_push_down_channel  = optional(string)
  }))
  default  = {}
  nullable = false

  validation {
    condition = alltrue([
      for contact in values(var.alert_contacts) : contains(["email", "mobile_app_ios", "mobile_app_android"], contact.type)
    ])
    error_message = "alert_contacts: type must be email, mobile_app_ios or mobile_app_android. Pro SMS and voice contacts cannot be managed; reference them by ID instead."
  }

  validation {
    condition = alltrue([
      for contact in values(var.alert_contacts) :
      contact.type != "email" || (contact.value != null && can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", coalesce(contact.value, "-"))))
    ])
    error_message = "alert_contacts: email contacts need value set to an email address."
  }

  validation {
    condition = alltrue([
      for contact in values(var.alert_contacts) :
      contact.notification_events == null || contains(["up_and_down", "down", "up", "none"], coalesce(contact.notification_events, "-"))
    ])
    error_message = "alert_contacts: notification_events must be up_and_down, down, up or none."
  }

  validation {
    condition = alltrue([
      for contact in values(var.alert_contacts) :
      contact.type == "mobile_app_android" || (contact.android_push_up_channel == null && contact.android_push_down_channel == null)
    ])
    error_message = "alert_contacts: android_push_up_channel and android_push_down_channel are only valid for mobile_app_android contacts."
  }
}

################################################################################
# Integrations
################################################################################

variable "integrations" {
  description = <<-EOT
    Integrations (Slack, webhook, PagerDuty, Microsoft Teams, Google Chat...) indexed by a key of your choice.
    Monitors of this module reference them by that key in `assigned_alert_contacts[*].integration`. `value` is
    usually a secret, such as a webhook URL: it is redacted in plans but stored in the Terraform state.
    `enable_notifications_for` is 1 for up and down, 2 for down only, 3 for up only and 4 for none.
  EOT
  type = map(object({
    name                     = string
    type                     = string
    value                    = string
    enable_notifications_for = optional(number, 1)
    ssl_expiration_reminder  = optional(bool, false)
    custom_value             = optional(string)
    # Webhook
    post_value              = optional(string)
    send_as_json            = optional(bool)
    send_as_post_parameters = optional(bool)
    send_as_query_string    = optional(bool)
    custom_headers          = optional(map(string))
    # PagerDuty
    location     = optional(string)
    auto_resolve = optional(bool)
    # Pushover
    priority = optional(string)
  }))
  default  = {}
  nullable = false

  validation {
    condition = alltrue([
      for integration in values(var.integrations) : contains([
        "slack", "webhook", "discord", "telegram", "pushover", "pushbullet", "msteams", "zapier", "pagerduty",
        "googlechat", "splunk", "mattermost",
      ], integration.type)
    ])
    error_message = "integrations: type must be one of slack, webhook, discord, telegram, pushover, pushbullet, msteams, zapier, pagerduty, googlechat, splunk or mattermost."
  }

  validation {
    condition     = alltrue([for integration in values(var.integrations) : contains([1, 2, 3, 4], integration.enable_notifications_for)])
    error_message = "integrations: enable_notifications_for must be 1 (up and down), 2 (down), 3 (up) or 4 (none)."
  }

  validation {
    condition     = alltrue([for integration in values(var.integrations) : trimspace(integration.value) != ""])
    error_message = "integrations: value must not be empty."
  }

  validation {
    condition = alltrue([
      for integration in values(var.integrations) :
      integration.type == "webhook" || (
        integration.post_value == null && integration.send_as_json == null && integration.send_as_post_parameters == null &&
        integration.send_as_query_string == null && integration.custom_headers == null
      )
    ])
    error_message = "integrations: post_value, send_as_json, send_as_post_parameters, send_as_query_string and custom_headers are only valid for webhook integrations."
  }

  validation {
    condition = alltrue([
      for integration in values(var.integrations) :
      contains(["slack", "telegram", "pushover"], integration.type) || integration.custom_value == null
    ])
    error_message = "integrations: custom_value is only valid for slack (#channel), telegram (chat_id) and pushover (device name) integrations."
  }

  validation {
    condition = alltrue([
      for integration in values(var.integrations) :
      integration.type == "pagerduty" || (integration.location == null && integration.auto_resolve == null)
    ])
    error_message = "integrations: location and auto_resolve are only valid for pagerduty integrations."
  }

  validation {
    condition = alltrue([
      for integration in values(var.integrations) :
      integration.location == null || contains(["us", "eu"], coalesce(integration.location, "-"))
    ])
    error_message = "integrations: location must be us or eu."
  }

  validation {
    condition = alltrue([
      for integration in values(var.integrations) :
      integration.priority == null || (
        integration.type == "pushover" && contains(["Lowest", "Low", "Normal", "High", "Emergency"], coalesce(integration.priority, "-"))
      )
    ])
    error_message = "integrations: priority is only valid for pushover integrations and must be Lowest, Low, Normal, High or Emergency."
  }
}

################################################################################
# Maintenance windows
################################################################################

variable "maintenance_windows" {
  description = <<-EOT
    Maintenance windows indexed by a key of your choice. Monitors of this module join a window by listing its
    key in `maintenance_windows`; that is the preferred way to assign monitors, because the monitor then owns the
    assignment. `monitor_ids` is for monitors managed outside this module and must not list monitors of this
    module. `days` is only used by weekly (1=Monday..7=Sunday) and monthly (1..31, or -1 for the last day)
    windows, `date` (YYYY-MM-DD) by `once` windows, `time` is HH:mm:ss and `duration` is in minutes.
  EOT
  type = map(object({
    name              = string
    interval          = string
    time              = string
    duration          = number
    date              = optional(string)
    days              = optional(set(number))
    auto_add_monitors = optional(bool)
    monitor_ids       = optional(set(number))
  }))
  default  = {}
  nullable = false

  validation {
    condition     = alltrue([for window in values(var.maintenance_windows) : contains(["once", "daily", "weekly", "monthly"], window.interval)])
    error_message = "maintenance_windows: interval must be once, daily, weekly or monthly."
  }

  validation {
    condition     = alltrue([for window in values(var.maintenance_windows) : can(regex("^([01][0-9]|2[0-3]):[0-5][0-9]:[0-5][0-9]$", window.time))])
    error_message = "maintenance_windows: time must be HH:mm:ss, for example 02:00:00."
  }

  validation {
    condition     = alltrue([for window in values(var.maintenance_windows) : window.duration > 0])
    error_message = "maintenance_windows: duration must be a positive number of minutes."
  }

  validation {
    condition = alltrue([
      for window in values(var.maintenance_windows) :
      window.interval != "once" || can(regex("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", coalesce(window.date, "-")))
    ])
    error_message = "maintenance_windows: once windows need date set as YYYY-MM-DD."
  }

  validation {
    condition = alltrue([
      for window in values(var.maintenance_windows) :
      !contains(["weekly", "monthly"], window.interval) || length(window.days == null ? [] : window.days) > 0
    ])
    error_message = "maintenance_windows: weekly and monthly windows need at least one day in days."
  }

  # The API silently ignores invalid days, so they are rejected here instead.
  validation {
    condition = alltrue([
      for window in values(var.maintenance_windows) : alltrue([
        for day in(window.days == null ? [] : window.days) :
        window.interval == "weekly" ? (day >= 1 && day <= 7) : window.interval == "monthly" ? ((day >= 1 && day <= 31) || day == -1) : false
      ])
    ])
    error_message = "maintenance_windows: days is only valid for weekly (1..7) and monthly (1..31 or -1) windows."
  }

  validation {
    condition = alltrue([
      for window in values(var.maintenance_windows) :
      !(window.auto_add_monitors == true && length(window.monitor_ids == null ? [] : window.monitor_ids) > 0)
    ])
    error_message = "maintenance_windows: monitor_ids must not be set when auto_add_monitors is true."
  }
}

################################################################################
# Defaults
################################################################################

variable "monitor_defaults" {
  description = <<-EOT
    Values used by every monitor that does not set the attribute itself. A monitor value always wins, and
    lists and objects (`assigned_alert_contacts`, `region_data`, `tags`...) are replaced, not merged: set
    `assigned_alert_contacts = []` on a monitor to opt out of the default contacts.

    The module defaults are the usual choice for website monitoring: `type = "HTTP"`, `interval = 300` (the
    shortest interval of the Free plan), `follow_redirections = true`, `check_ssl_errors = true`,
    `ssl_expiration_reminder = true` and `domain_expiration_reminder = false`. Defaults are only applied where
    UptimeRobot accepts the attribute: `follow_redirections`, `http_method_type`, `auth_type` and
    `success_http_response_codes` on HTTP, KEYWORD and API monitors, and the two SSL flags on those types with
    an https:// URL. Other monitors leave them unset.
  EOT
  type = object({
    type                         = optional(string, "HTTP")
    interval                     = optional(number, 300)
    timeout                      = optional(number)
    follow_redirections          = optional(bool, true)
    check_ssl_errors             = optional(bool, true)
    ssl_expiration_reminder      = optional(bool, true)
    domain_expiration_reminder   = optional(bool, false)
    auth_type                    = optional(string)
    http_method_type             = optional(string)
    success_http_response_codes  = optional(set(string))
    tags                         = optional(set(string))
    regional_data                = optional(string)
    response_time_threshold_mode = optional(string)
    region_data = optional(object({
      auto_select = optional(bool)
      regions     = optional(set(string))
      thresholds  = optional(map(number))
    }))
    assigned_alert_contacts = optional(list(object({
      alert_contact    = optional(string)
      integration      = optional(string)
      alert_contact_id = optional(string)
      threshold        = optional(number, 0)
      recurrence       = optional(number, 0)
    })))
  })
  default  = {}
  nullable = false

  validation {
    condition     = contains(["HTTP", "KEYWORD", "PING", "PORT", "HEARTBEAT", "DNS", "API", "UDP"], var.monitor_defaults.type)
    error_message = "monitor_defaults: type must be one of HTTP, KEYWORD, PING, PORT, HEARTBEAT, DNS, API or UDP (uppercase)."
  }

  validation {
    condition     = var.monitor_defaults.interval > 0
    error_message = "monitor_defaults: interval must be a positive number of seconds."
  }

  validation {
    condition = alltrue([
      for contact in(var.monitor_defaults.assigned_alert_contacts == null ? [] : var.monitor_defaults.assigned_alert_contacts) :
      length([for reference in [contact.alert_contact, contact.integration, contact.alert_contact_id] : reference if reference != null]) == 1 &&
      (contact.alert_contact == null || contains(keys(var.alert_contacts), coalesce(contact.alert_contact, "-"))) &&
      (contact.integration == null || contains(keys(var.integrations), coalesce(contact.integration, "-"))) &&
      (contact.alert_contact_id == null || can(regex("^[0-9]+$", coalesce(contact.alert_contact_id, "-")))) &&
      contact.threshold >= 0 && contact.recurrence >= 0
    ])
    error_message = "monitor_defaults: each item of assigned_alert_contacts must set exactly one of alert_contact (a key of alert_contacts), integration (a key of integrations) or a numeric alert_contact_id, with threshold and recurrence of zero or more."
  }

  validation {
    condition     = alltrue([for tag in(var.monitor_defaults.tags == null ? [] : var.monitor_defaults.tags) : tag == lower(tag) && trimspace(tag) != ""])
    error_message = "monitor_defaults: tags must be lowercase and not empty."
  }
}

variable "psp_defaults" {
  description = <<-EOT
    Values used by every public status page that does not set the attribute itself. A page value always wins,
    and `custom_settings` is replaced as a whole, not merged. There are no module defaults: an attribute set
    in neither place is left unmanaged.
  EOT
  type = object({
    monitor_sort                   = optional(string)
    no_index                       = optional(bool)
    hide_url_links                 = optional(bool)
    subscription                   = optional(bool)
    show_cookie_bar                = optional(bool)
    share_analytics_consent        = optional(bool)
    use_small_cookie_consent_modal = optional(bool)
    custom_settings = optional(object({
      colors = optional(object({
        link = optional(string)
        main = optional(string)
        text = optional(string)
      }))
      features = optional(object({
        enable_details_page    = optional(bool)
        enable_floating_status = optional(bool)
        hide_paused_monitors   = optional(bool)
        show_bars              = optional(bool)
        show_monitor_url       = optional(bool)
        show_outage_details    = optional(bool)
        show_outage_updates    = optional(bool)
        show_overall_uptime    = optional(bool)
        show_uptime_percentage = optional(bool)
      }))
      font = optional(object({
        family = optional(string)
      }))
      page = optional(object({
        density             = optional(string)
        layout              = optional(string)
        show_monitor_groups = optional(bool)
        theme               = optional(string)
      }))
    }))
  })
  default  = {}
  nullable = false

  validation {
    condition = var.psp_defaults.monitor_sort == null || contains(
      ["friendly_name_asc", "friendly_name_desc", "status_up_down_paused", "status_down_up_paused"], coalesce(var.psp_defaults.monitor_sort, "-")
    )
    error_message = "psp_defaults: monitor_sort must be friendly_name_asc, friendly_name_desc, status_up_down_paused or status_down_up_paused."
  }
}

################################################################################
# Monitors
################################################################################

variable "monitors" {
  description = <<-EOT
    Monitors indexed by a key of your choice. Attribute names follow the `uptimerobot_monitor` resource, except
    for references to other objects of this module, made by key:

    - `group`: key of `monitor_groups`. Use `group_id` instead for a group managed elsewhere (0 is the default group).
    - `assigned_alert_contacts`: each item sets exactly one of `alert_contact` (key of `alert_contacts`),
      `integration` (key of `integrations`) or `alert_contact_id` (ID of a contact or integration managed
      elsewhere, such as a Pro SMS contact). `threshold` is the delay in minutes before the first notification
      and `recurrence` the repeat interval in minutes; both must be 0 on the Free plan.
    - `maintenance_windows`: keys of `maintenance_windows`. Use `maintenance_window_ids` for windows managed elsewhere.

    `type`, `interval` and the attributes listed in `monitor_defaults` fall back to `monitor_defaults` when
    they are unset; set them on a monitor only where it differs. Most other optional attributes left unset are
    not managed and keep their remote value; an empty list or map clears it.
  EOT
  type = map(object({
    name     = string
    type     = optional(string)
    interval = optional(number)
    url      = optional(string)
    timeout  = optional(number)

    group    = optional(string)
    group_id = optional(number)

    tags          = optional(set(string))
    custom_fields = optional(map(string))
    is_paused     = optional(bool)

    assigned_alert_contacts = optional(list(object({
      alert_contact    = optional(string)
      integration      = optional(string)
      alert_contact_id = optional(string)
      threshold        = optional(number, 0)
      recurrence       = optional(number, 0)
    })))

    maintenance_windows    = optional(set(string))
    maintenance_window_ids = optional(set(number))

    # HTTP, KEYWORD and API
    http_method_type            = optional(string)
    auth_type                   = optional(string)
    http_username               = optional(string)
    http_password               = optional(string)
    custom_http_headers         = optional(map(string))
    follow_redirections         = optional(bool)
    success_http_response_codes = optional(set(string))
    post_value_data             = optional(string)
    post_value_kv               = optional(map(string))
    ssl_expiration_reminder     = optional(bool)
    check_ssl_errors            = optional(bool)
    domain_expiration_reminder  = optional(bool)

    # KEYWORD
    keyword_type      = optional(string)
    keyword_value     = optional(string)
    keyword_case_type = optional(string)

    # PORT and UDP
    port                 = optional(number)
    port_alert_condition = optional(string)

    # HEARTBEAT
    grace_period = optional(number)

    # Regions and slow response alerts
    regional_data = optional(string)
    region_data = optional(object({
      auto_select = optional(bool)
      regions     = optional(set(string))
      thresholds  = optional(map(number))
    }))
    response_time_threshold      = optional(number)
    response_time_threshold_mode = optional(string)

    config = optional(object({
      ssl_expiration_period_days = optional(set(number))
      ip_version                 = optional(string)
      application_error_retries  = optional(number)
      dns_records = optional(object({
        a      = optional(set(string))
        aaaa   = optional(set(string))
        cname  = optional(set(string))
        dnskey = optional(set(string))
        ds     = optional(set(string))
        mx     = optional(set(string))
        ns     = optional(set(string))
        nsec   = optional(set(string))
        nsec3  = optional(set(string))
        ptr    = optional(set(string))
        soa    = optional(set(string))
        spf    = optional(set(string))
        srv    = optional(set(string))
        txt    = optional(set(string))
      }))
      api_assertions = optional(object({
        logic = optional(string)
        checks = optional(list(object({
          property   = string
          comparison = string
          target     = optional(string)
        })))
      }))
      udp = optional(object({
        packet_loss_threshold = optional(number)
        payload               = optional(string)
      }))
    }))
  }))
  default  = {}
  nullable = false

  validation {
    condition = alltrue([
      for monitor in values(var.monitors) :
      monitor.type == null || contains(["HTTP", "KEYWORD", "PING", "PORT", "HEARTBEAT", "DNS", "API", "UDP"], coalesce(monitor.type, "-"))
    ])
    error_message = "monitors: type must be one of HTTP, KEYWORD, PING, PORT, HEARTBEAT, DNS, API or UDP (uppercase)."
  }

  validation {
    condition     = alltrue([for monitor in values(var.monitors) : trimspace(monitor.name) != ""])
    error_message = "monitors: name must not be empty."
  }

  validation {
    condition     = alltrue([for monitor in values(var.monitors) : monitor.interval == null || coalesce(monitor.interval, 1) > 0])
    error_message = "monitors: interval must be a positive number of seconds."
  }

  # UptimeRobot generates the URL of a heartbeat monitor; every other type needs one.
  validation {
    condition = alltrue([
      for monitor in values(var.monitors) :
      coalesce(monitor.type, var.monitor_defaults.type) == "HEARTBEAT" ? monitor.url == null : (monitor.url != null && trimspace(coalesce(monitor.url, " ")) != "")
    ])
    error_message = "monitors: url is required for every type except HEARTBEAT, and must not be set for HEARTBEAT monitors (UptimeRobot generates it)."
  }

  validation {
    condition = alltrue([
      for monitor in values(var.monitors) : alltrue([for tag in(monitor.tags == null ? [] : monitor.tags) : tag == lower(tag) && trimspace(tag) != ""])
    ])
    error_message = "monitors: tags must be lowercase and not empty."
  }

  validation {
    condition     = alltrue([for monitor in values(var.monitors) : !(monitor.group != null && monitor.group_id != null)])
    error_message = "monitors: set group (a key of monitor_groups) or group_id (an existing group ID), not both."
  }

  validation {
    condition = alltrue([
      for monitor in values(var.monitors) :
      monitor.group == null || contains(keys(var.monitor_groups), coalesce(monitor.group, "-"))
    ])
    error_message = "monitors: group must be a key of monitor_groups."
  }

  validation {
    condition = alltrue([
      for monitor in values(var.monitors) : alltrue([
        for contact in(monitor.assigned_alert_contacts == null ? [] : monitor.assigned_alert_contacts) :
        length([for reference in [contact.alert_contact, contact.integration, contact.alert_contact_id] : reference if reference != null]) == 1
      ])
    ])
    error_message = "monitors: each item of assigned_alert_contacts must set exactly one of alert_contact, integration or alert_contact_id."
  }

  validation {
    condition = alltrue([
      for monitor in values(var.monitors) : alltrue([
        for contact in(monitor.assigned_alert_contacts == null ? [] : monitor.assigned_alert_contacts) :
        (contact.alert_contact == null || contains(keys(var.alert_contacts), coalesce(contact.alert_contact, "-"))) &&
        (contact.integration == null || contains(keys(var.integrations), coalesce(contact.integration, "-"))) &&
        (contact.alert_contact_id == null || can(regex("^[0-9]+$", coalesce(contact.alert_contact_id, "-"))))
      ])
    ])
    error_message = "monitors: assigned_alert_contacts must reference a key of alert_contacts, a key of integrations, or a numeric alert_contact_id."
  }

  validation {
    condition = alltrue([
      for monitor in values(var.monitors) : alltrue([
        for contact in(monitor.assigned_alert_contacts == null ? [] : monitor.assigned_alert_contacts) :
        contact.threshold >= 0 && contact.recurrence >= 0
      ])
    ])
    error_message = "monitors: threshold and recurrence of assigned_alert_contacts must be zero or a positive number of minutes."
  }

  validation {
    condition = alltrue([
      for monitor in values(var.monitors) : alltrue([
        for window in(monitor.maintenance_windows == null ? [] : monitor.maintenance_windows) : contains(keys(var.maintenance_windows), window)
      ])
    ])
    error_message = "monitors: maintenance_windows must list keys of maintenance_windows."
  }

  validation {
    condition     = alltrue([for monitor in values(var.monitors) : !(monitor.post_value_data != null && monitor.post_value_kv != null)])
    error_message = "monitors: post_value_data and post_value_kv are mutually exclusive."
  }

  validation {
    condition = alltrue([
      for monitor in values(var.monitors) :
      monitor.region_data == null || alltrue([
        for region in(try(monitor.region_data.regions, null) == null ? [] : monitor.region_data.regions) : contains(["na", "eu", "as", "oc"], region)
      ])
    ])
    error_message = "monitors: region_data.regions must only contain na, eu, as or oc."
  }

  validation {
    condition = alltrue([
      for monitor in values(var.monitors) :
      monitor.response_time_threshold_mode == null || contains(["off", "manual", "auto"], coalesce(monitor.response_time_threshold_mode, "-"))
    ])
    error_message = "monitors: response_time_threshold_mode must be off, manual or auto."
  }
}

################################################################################
# Public status pages
################################################################################

variable "psps" {
  description = <<-EOT
    Public status pages indexed by a key of your choice. `monitors` lists keys of `monitors` shown on the page;
    `monitor_ids` lists IDs of monitors managed elsewhere, and `tag_ids` adds every monitor with those tags.
    Set `auto_add_monitors = true` to show every current and future monitor instead. `password` is stored in
    the Terraform state. `icon` and `logo` are paths to local files on the machine that runs Terraform.
  EOT
  type = map(object({
    name                           = string
    monitors                       = optional(set(string))
    monitor_ids                    = optional(set(number))
    tag_ids                        = optional(set(number))
    auto_add_monitors              = optional(bool)
    monitor_sort                   = optional(string)
    custom_domain                  = optional(string)
    homepage_link                  = optional(string)
    ga_code                        = optional(string)
    icon                           = optional(string)
    logo                           = optional(string)
    password                       = optional(string)
    status                         = optional(string)
    subscription                   = optional(bool)
    hide_url_links                 = optional(bool)
    no_index                       = optional(bool)
    show_cookie_bar                = optional(bool)
    share_analytics_consent        = optional(bool)
    use_small_cookie_consent_modal = optional(bool)
    custom_settings = optional(object({
      colors = optional(object({
        link = optional(string)
        main = optional(string)
        text = optional(string)
      }))
      features = optional(object({
        enable_details_page    = optional(bool)
        enable_floating_status = optional(bool)
        hide_paused_monitors   = optional(bool)
        show_bars              = optional(bool)
        show_monitor_url       = optional(bool)
        show_outage_details    = optional(bool)
        show_outage_updates    = optional(bool)
        show_overall_uptime    = optional(bool)
        show_uptime_percentage = optional(bool)
      }))
      font = optional(object({
        family = optional(string)
      }))
      page = optional(object({
        density             = optional(string)
        layout              = optional(string)
        show_monitor_groups = optional(bool)
        theme               = optional(string)
      }))
    }))
  }))
  default  = {}
  nullable = false

  validation {
    condition     = alltrue([for psp in values(var.psps) : trimspace(psp.name) != ""])
    error_message = "psps: name must not be empty."
  }

  validation {
    condition = alltrue([
      for psp in values(var.psps) : alltrue([for monitor in(psp.monitors == null ? [] : psp.monitors) : contains(keys(var.monitors), monitor)])
    ])
    error_message = "psps: monitors must list keys of monitors."
  }

  validation {
    condition = alltrue([
      for psp in values(var.psps) :
      psp.auto_add_monitors != true || (length(psp.monitors == null ? [] : psp.monitors) == 0 && length(psp.monitor_ids == null ? [] : psp.monitor_ids) == 0)
    ])
    error_message = "psps: monitors and monitor_ids must be empty when auto_add_monitors is true."
  }

  validation {
    condition = alltrue([
      for psp in values(var.psps) :
      psp.monitor_sort == null || contains(["friendly_name_asc", "friendly_name_desc", "status_up_down_paused", "status_down_up_paused"], coalesce(psp.monitor_sort, "-"))
    ])
    error_message = "psps: monitor_sort must be friendly_name_asc, friendly_name_desc, status_up_down_paused or status_down_up_paused."
  }
}

variable "psp_announcements" {
  description = <<-EOT
    Announcements of public status pages, indexed by a key of your choice. Each one sets exactly one of `psp`
    (key of `psps`) or `psp_id` (ID of a page managed elsewhere). `status` is offline, pending, published or
    archived; `type` is info, maintenance or issue; `start_date` and `end_date` are RFC3339 timestamps. Leave
    `is_pinned` unset to leave the pinned announcement of the page unmanaged.
  EOT
  type = map(object({
    psp        = optional(string)
    psp_id     = optional(number)
    title      = string
    content    = string
    status     = optional(string)
    type       = optional(string)
    start_date = optional(string)
    end_date   = optional(string)
    is_pinned  = optional(bool)
  }))
  default  = {}
  nullable = false

  validation {
    condition     = alltrue([for announcement in values(var.psp_announcements) : (announcement.psp == null) != (announcement.psp_id == null)])
    error_message = "psp_announcements: set exactly one of psp (a key of psps) or psp_id."
  }

  validation {
    condition = alltrue([
      for announcement in values(var.psp_announcements) :
      announcement.psp == null || contains(keys(var.psps), coalesce(announcement.psp, "-"))
    ])
    error_message = "psp_announcements: psp must be a key of psps."
  }

  validation {
    condition = alltrue([
      for announcement in values(var.psp_announcements) :
      announcement.status == null || contains(["offline", "pending", "published", "archived"], coalesce(announcement.status, "-"))
    ])
    error_message = "psp_announcements: status must be offline, pending, published or archived."
  }

  validation {
    condition = alltrue([
      for announcement in values(var.psp_announcements) :
      announcement.type == null || contains(["info", "maintenance", "issue"], coalesce(announcement.type, "-"))
    ])
    error_message = "psp_announcements: type must be info, maintenance or issue."
  }

  validation {
    condition = length([
      for announcement in values(var.psp_announcements) : announcement if announcement.is_pinned == true
      ]) == length(distinct([
        for announcement in values(var.psp_announcements) : coalesce(announcement.psp, tostring(announcement.psp_id)) if announcement.is_pinned == true
    ]))
    error_message = "psp_announcements: a status page can only have one pinned announcement."
  }
}
