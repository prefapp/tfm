################################################################################
# Maintenance windows
#
# Monitors of this module join a window from the monitor side (monitors[*].maintenance_windows), so
# monitor_ids is left to the provider unless the window is given monitors managed elsewhere. Setting both
# for the same window would make the window and its monitors fight over the assignment on every plan.
################################################################################

# https://registry.terraform.io/providers/uptimerobot/uptimerobot/1.15.0/docs/resources/maintenance_window
resource "uptimerobot_maintenance_window" "this" {
  for_each = var.maintenance_windows

  name              = each.value.name
  interval          = each.value.interval
  time              = each.value.time
  duration          = each.value.duration
  date              = each.value.date
  days              = each.value.days
  auto_add_monitors = each.value.auto_add_monitors
  monitor_ids       = each.value.monitor_ids
}
