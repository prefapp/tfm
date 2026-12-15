################################################################################
# Alert contacts
#
# Personal contacts of the owner of the API key. Pro SMS and voice contacts are read-only in the public API:
# monitors reference them by ID instead.
################################################################################

# https://registry.terraform.io/providers/uptimerobot/uptimerobot/1.15.0/docs/resources/alert_contact
resource "uptimerobot_alert_contact" "this" {
  for_each = var.alert_contacts

  name                       = each.value.name
  type                       = each.value.type
  value                      = each.value.value
  notification_events        = each.value.notification_events
  ssl_expiration_reminder    = each.value.ssl_expiration_reminder
  is_active                  = each.value.is_active
  push_token                 = each.value.push_token
  one_signal_user_id         = each.value.one_signal_user_id
  one_signal_subscription_id = each.value.one_signal_subscription_id
  device_fingerprint         = each.value.device_fingerprint
  android_push_up_channel    = each.value.android_push_up_channel
  android_push_down_channel  = each.value.android_push_down_channel
}

################################################################################
# Integrations
################################################################################

# https://registry.terraform.io/providers/uptimerobot/uptimerobot/1.15.0/docs/resources/integration
resource "uptimerobot_integration" "this" {
  for_each = var.integrations

  name                     = each.value.name
  type                     = each.value.type
  value                    = each.value.value
  enable_notifications_for = each.value.enable_notifications_for
  ssl_expiration_reminder  = each.value.ssl_expiration_reminder
  custom_value             = each.value.custom_value
  post_value               = each.value.post_value
  send_as_json             = each.value.send_as_json
  send_as_post_parameters  = each.value.send_as_post_parameters
  send_as_query_string     = each.value.send_as_query_string
  custom_headers           = each.value.custom_headers
  location                 = each.value.location
  auto_resolve             = each.value.auto_resolve
  priority                 = each.value.priority
}
