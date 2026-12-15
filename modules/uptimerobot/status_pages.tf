################################################################################
# Public status pages
################################################################################

locals {
  # Monitors of this module (by key) and monitors managed elsewhere (by ID). null when neither is set, so the
  # provider keeps the remote list. Keys are looked up leniently so that `terraform import` of one object
  # at a time works (see monitors.tf).
  psp_monitor_ids = {
    for key, psp in var.psps : key => (
      psp.monitors == null && psp.monitor_ids == null ? null : toset(concat(
        [for monitor in(psp.monitors == null ? [] : psp.monitors) : local.monitor_ids[monitor] if contains(keys(local.monitor_ids), monitor)],
        tolist(psp.monitor_ids == null ? [] : psp.monitor_ids),
      ))
    )
  }
}

resource "uptimerobot_psp" "this" {
  for_each = var.psps

  name                           = each.value.name
  monitor_ids                    = local.psp_monitor_ids[each.key]
  tag_ids                        = each.value.tag_ids
  auto_add_monitors              = each.value.auto_add_monitors
  monitor_sort                   = each.value.monitor_sort
  custom_domain                  = each.value.custom_domain
  homepage_link                  = each.value.homepage_link
  ga_code                        = each.value.ga_code
  icon                           = each.value.icon
  logo                           = each.value.logo
  password                       = each.value.password
  status                         = each.value.status
  subscription                   = each.value.subscription
  hide_url_links                 = each.value.hide_url_links
  no_index                       = each.value.no_index
  show_cookie_bar                = each.value.show_cookie_bar
  share_analytics_consent        = each.value.share_analytics_consent
  use_small_cookie_consent_modal = each.value.use_small_cookie_consent_modal
  custom_settings                = each.value.custom_settings
}

################################################################################
# Public status page announcements
################################################################################

resource "uptimerobot_psp_announcement" "this" {
  for_each = var.psp_announcements

  psp_id     = each.value.psp != null ? lookup(local.psp_ids, each.value.psp, null) : each.value.psp_id
  title      = each.value.title
  content    = each.value.content
  status     = each.value.status
  type       = each.value.type
  start_date = each.value.start_date
  end_date   = each.value.end_date
  is_pinned  = each.value.is_pinned
}
