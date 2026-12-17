output "monitor_group_ids" {
  description = "IDs of the monitor groups, indexed by the keys of monitor_groups."
  value       = local.monitor_group_ids
}

output "alert_contact_ids" {
  description = "IDs of the alert contacts, indexed by the keys of alert_contacts. Use them as alert_contact_id in monitors managed elsewhere."
  value       = local.alert_contact_ids
}

output "integration_ids" {
  description = "IDs of the integrations, indexed by the keys of integrations. Use them as alert_contact_id in monitors managed elsewhere."
  value       = local.integration_ids
}

output "maintenance_window_ids" {
  description = "IDs of the maintenance windows, indexed by the keys of maintenance_windows."
  value       = local.maintenance_window_ids
}

output "monitor_ids" {
  description = "IDs of the monitors, indexed by the keys of monitors."
  value       = local.monitor_ids
}

output "monitors" {
  description = "Monitors indexed by the keys of monitors. url is null for HEARTBEAT monitors: see heartbeat_urls."
  value = {
    for key, monitor in uptimerobot_monitor.this : key => {
      id       = tonumber(monitor.id)
      name     = monitor.name
      type     = monitor.type
      url      = monitor.type == "HEARTBEAT" ? null : monitor.url
      interval = monitor.interval
      group_id = monitor.group_id
      tags     = monitor.tags
      status   = monitor.status
    }
  }
}

output "heartbeat_urls" {
  description = "URLs that HEARTBEAT monitors expect to be called, indexed by the keys of monitors. Anyone who knows one can report the job as alive, so they are sensitive."
  sensitive   = true
  value       = { for key, monitor in uptimerobot_monitor.this : key => monitor.url if monitor.type == "HEARTBEAT" }
}

output "psp_ids" {
  description = "IDs of the public status pages, indexed by the keys of psps."
  value       = local.psp_ids
}

output "psps" {
  description = "Public status pages indexed by the keys of psps. url_key is the identifier in https://stats.uptimerobot.com/<url_key>."
  value = {
    for key, psp in uptimerobot_psp.this : key => {
      id             = tonumber(psp.id)
      name           = psp.name
      url_key        = psp.url_key
      custom_domain  = psp.custom_domain
      monitors_count = psp.monitors_count
      status         = psp.status
    }
  }
}

output "psp_announcement_ids" {
  description = "IDs of the public status page announcements, indexed by the keys of psp_announcements."
  value       = { for key, announcement in uptimerobot_psp_announcement.this : key => tonumber(announcement.id) }
}
