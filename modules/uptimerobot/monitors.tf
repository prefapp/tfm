################################################################################
# Monitors
#
# Every attribute listed in var.monitor_defaults takes the monitor value when it is set and the default
# otherwise. Defaults are only applied where UptimeRobot accepts the attribute, so that a default meant for
# website checks never breaks a PING, PORT or HEARTBEAT monitor (the provider rejects, for example, SSL flags
# on anything but an HTTP, KEYWORD or API monitor with an https:// URL).
#
# Other optional attributes are passed as null when unset. For most of them the provider reads null as
# "not managed" and keeps the remote value. auth_type, check_ssl_errors, ssl_expiration_reminder,
# domain_expiration_reminder and follow_redirections have provider defaults instead, so an unset value
# resets them: that is why the module gives them defaults of its own.
################################################################################

locals {
  monitor_defaults = var.monitor_defaults

  monitor_types = { for key, monitor in var.monitors : key => coalesce(monitor.type, local.monitor_defaults.type) }

  # HTTP, KEYWORD and API monitors accept the HTTP settings; the SSL flags also need an https:// URL.
  monitor_is_http = { for key, type in local.monitor_types : key => contains(["HTTP", "KEYWORD", "API"], type) }
  monitor_is_https = {
    for key, monitor in var.monitors : key => local.monitor_is_http[key] && startswith(lower(coalesce(monitor.url, "-")), "https://")
  }

  monitor_settings = {
    for key, monitor in var.monitors : key => {
      interval = monitor.interval != null ? monitor.interval : local.monitor_defaults.interval
      # A HEARTBEAT monitor has no timeout.
      timeout = monitor.timeout != null ? monitor.timeout : (local.monitor_types[key] == "HEARTBEAT" ? null : local.monitor_defaults.timeout)
      tags    = monitor.tags != null ? monitor.tags : local.monitor_defaults.tags

      follow_redirections         = monitor.follow_redirections != null ? monitor.follow_redirections : (local.monitor_is_http[key] ? local.monitor_defaults.follow_redirections : null)
      auth_type                   = monitor.auth_type != null ? monitor.auth_type : (local.monitor_is_http[key] ? local.monitor_defaults.auth_type : null)
      http_method_type            = monitor.http_method_type != null ? monitor.http_method_type : (local.monitor_is_http[key] ? local.monitor_defaults.http_method_type : null)
      success_http_response_codes = monitor.success_http_response_codes != null ? monitor.success_http_response_codes : (local.monitor_is_http[key] ? local.monitor_defaults.success_http_response_codes : null)
      check_ssl_errors            = monitor.check_ssl_errors != null ? monitor.check_ssl_errors : (local.monitor_is_https[key] ? local.monitor_defaults.check_ssl_errors : null)
      ssl_expiration_reminder     = monitor.ssl_expiration_reminder != null ? monitor.ssl_expiration_reminder : (local.monitor_is_https[key] ? local.monitor_defaults.ssl_expiration_reminder : null)
      domain_expiration_reminder  = monitor.domain_expiration_reminder != null ? monitor.domain_expiration_reminder : local.monitor_defaults.domain_expiration_reminder

      regional_data = monitor.regional_data != null ? monitor.regional_data : local.monitor_defaults.regional_data
      region_data   = monitor.region_data != null ? monitor.region_data : local.monitor_defaults.region_data
      # HEARTBEAT and DNS monitors have no slow response alerts.
      response_time_threshold_mode = monitor.response_time_threshold_mode != null ? monitor.response_time_threshold_mode : (
        contains(["HEARTBEAT", "DNS"], local.monitor_types[key]) ? null : local.monitor_defaults.response_time_threshold_mode
      )

      assigned_alert_contacts = monitor.assigned_alert_contacts != null ? monitor.assigned_alert_contacts : local.monitor_defaults.assigned_alert_contacts
    }
  }

  # Keys and IDs of alert contacts, integrations and maintenance windows resolved to the IDs the provider
  # expects. null stays null, so an unset list leaves the remote assignment untouched.
  #
  # References are looked up leniently (skipped when the key is missing) on purpose. In a plan or an apply
  # every key is present, because the variable validations reject unknown keys and the resource maps are
  # keyed by the input maps. But `terraform import` imports one object at a time and evaluates the whole
  # configuration against a partial state: a strict lookup of an object that is not imported yet would
  # make the import fail.
  monitor_alert_contacts = {
    for key, settings in local.monitor_settings : key => settings.assigned_alert_contacts == null ? null : [
      for contact in settings.assigned_alert_contacts : {
        alert_contact_id = (
          contact.alert_contact != null ? lookup(local.alert_contact_ids, contact.alert_contact, null) :
          contact.integration != null ? lookup(local.integration_ids, contact.integration, null) :
          contact.alert_contact_id
        )
        threshold  = contact.threshold
        recurrence = contact.recurrence
      }
      if contact.alert_contact_id != null ||
      (contact.alert_contact != null && contains(keys(local.alert_contact_ids), coalesce(contact.alert_contact, "-"))) ||
      (contact.integration != null && contains(keys(local.integration_ids), coalesce(contact.integration, "-")))
    ]
  }

  monitor_maintenance_window_ids = {
    for key, monitor in var.monitors : key => (
      monitor.maintenance_windows == null && monitor.maintenance_window_ids == null ? null : toset(concat(
        [
          for window in(monitor.maintenance_windows == null ? [] : monitor.maintenance_windows) :
          local.maintenance_window_ids[window] if contains(keys(local.maintenance_window_ids), window)
        ],
        tolist(monitor.maintenance_window_ids == null ? [] : monitor.maintenance_window_ids),
      ))
    )
  }
}

# https://registry.terraform.io/providers/uptimerobot/uptimerobot/1.15.0/docs/resources/monitor
resource "uptimerobot_monitor" "this" {
  for_each = var.monitors

  name     = each.value.name
  type     = local.monitor_types[each.key]
  interval = local.monitor_settings[each.key].interval
  url      = each.value.url
  timeout  = local.monitor_settings[each.key].timeout

  group_id      = each.value.group != null ? lookup(local.monitor_group_ids, each.value.group, null) : each.value.group_id
  tags          = local.monitor_settings[each.key].tags
  custom_fields = each.value.custom_fields
  is_paused     = each.value.is_paused

  assigned_alert_contacts = local.monitor_alert_contacts[each.key]
  maintenance_window_ids  = local.monitor_maintenance_window_ids[each.key]

  # HTTP, KEYWORD and API
  http_method_type            = local.monitor_settings[each.key].http_method_type
  auth_type                   = local.monitor_settings[each.key].auth_type
  http_username               = each.value.http_username
  http_password               = each.value.http_password
  custom_http_headers         = each.value.custom_http_headers
  follow_redirections         = local.monitor_settings[each.key].follow_redirections
  success_http_response_codes = local.monitor_settings[each.key].success_http_response_codes
  post_value_data             = each.value.post_value_data
  post_value_kv               = each.value.post_value_kv
  ssl_expiration_reminder     = local.monitor_settings[each.key].ssl_expiration_reminder
  check_ssl_errors            = local.monitor_settings[each.key].check_ssl_errors
  domain_expiration_reminder  = local.monitor_settings[each.key].domain_expiration_reminder

  # KEYWORD
  keyword_type      = each.value.keyword_type
  keyword_value     = each.value.keyword_value
  keyword_case_type = each.value.keyword_case_type

  # PORT and UDP
  port                 = each.value.port
  port_alert_condition = each.value.port_alert_condition

  # HEARTBEAT
  grace_period = each.value.grace_period

  # Regions and slow response alerts
  regional_data                = local.monitor_settings[each.key].regional_data
  region_data                  = local.monitor_settings[each.key].region_data
  response_time_threshold      = each.value.response_time_threshold
  response_time_threshold_mode = local.monitor_settings[each.key].response_time_threshold_mode

  config = each.value.config
}
