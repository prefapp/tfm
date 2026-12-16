################################################################################
# Cross references
#
# Objects of this module reference each other by the keys of their input maps. These locals turn those
# keys into the numeric IDs the provider expects. The dependency graph has no cycles:
#
#   monitor_groups, alert_contacts, integrations, maintenance_windows -> monitors -> psps -> psp_announcements
################################################################################

locals {
  monitor_group_ids      = { for key, group in uptimerobot_monitor_group.this : key => tonumber(group.id) }
  alert_contact_ids      = { for key, contact in uptimerobot_alert_contact.this : key => contact.id }
  integration_ids        = { for key, integration in uptimerobot_integration.this : key => integration.id }
  maintenance_window_ids = { for key, window in uptimerobot_maintenance_window.this : key => tonumber(window.id) }
  monitor_ids            = { for key, monitor in uptimerobot_monitor.this : key => tonumber(monitor.id) }
  psp_ids                = { for key, psp in uptimerobot_psp.this : key => tonumber(psp.id) }
}

################################################################################
# Monitor groups
################################################################################

# https://registry.terraform.io/providers/uptimerobot/uptimerobot/1.15.0/docs/resources/monitor_group
resource "uptimerobot_monitor_group" "this" {
  for_each = var.monitor_groups

  name                  = each.value.name
  monitors_new_group_id = each.value.monitors_new_group_id
}
