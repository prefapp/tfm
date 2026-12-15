################################################################################
# Monitors
#
# Optional attributes are passed as null when the caller leaves them unset. For most attributes the provider
# reads null as "not managed" and keeps the remote value. auth_type, check_ssl_errors,
# ssl_expiration_reminder, domain_expiration_reminder and follow_redirections are the exception: they have
# provider defaults, so an unset value resets them.
################################################################################

locals {
  # Keys and IDs of alert contacts, integrations and maintenance windows resolved to the IDs the provider
  # expects. null stays null, so an unset list leaves the remote assignment untouched.
  #
  # References are looked up leniently (skipped when the key is missing) on purpose. In a plan or an apply
  # every key is present, because the variable validations reject unknown keys and the resource maps are
  # keyed by the input maps. But `terraform import` imports one object at a time and evaluates the whole
  # configuration against a partial state: a strict lookup of an object that is not imported yet would
  # make the import fail.
  monitor_alert_contacts = {
    for key, monitor in var.monitors : key => monitor.assigned_alert_contacts == null ? null : [
      for contact in monitor.assigned_alert_contacts : {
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

resource "uptimerobot_monitor" "this" {
  for_each = var.monitors

  name     = each.value.name
  type     = each.value.type
  interval = each.value.interval
  url      = each.value.url
  timeout  = each.value.timeout

  group_id      = each.value.group != null ? lookup(local.monitor_group_ids, each.value.group, null) : each.value.group_id
  tags          = each.value.tags
  custom_fields = each.value.custom_fields
  is_paused     = each.value.is_paused

  assigned_alert_contacts = local.monitor_alert_contacts[each.key]
  maintenance_window_ids  = local.monitor_maintenance_window_ids[each.key]

  # HTTP, KEYWORD and API
  http_method_type            = each.value.http_method_type
  auth_type                   = each.value.auth_type
  http_username               = each.value.http_username
  http_password               = each.value.http_password
  custom_http_headers         = each.value.custom_http_headers
  follow_redirections         = each.value.follow_redirections
  success_http_response_codes = each.value.success_http_response_codes
  post_value_data             = each.value.post_value_data
  post_value_kv               = each.value.post_value_kv
  ssl_expiration_reminder     = each.value.ssl_expiration_reminder
  check_ssl_errors            = each.value.check_ssl_errors
  domain_expiration_reminder  = each.value.domain_expiration_reminder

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
  regional_data                = each.value.regional_data
  region_data                  = each.value.region_data
  response_time_threshold      = each.value.response_time_threshold
  response_time_threshold_mode = each.value.response_time_threshold_mode

  config = each.value.config
}
