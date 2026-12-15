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

# Attributes listed in var.psp_defaults take the page value when it is set and the default otherwise.
# https://registry.terraform.io/providers/uptimerobot/uptimerobot/1.15.0/docs/resources/psp
resource "uptimerobot_psp" "this" {
  for_each = var.psps

  name                           = each.value.name
  monitor_ids                    = local.psp_monitor_ids[each.key]
  tag_ids                        = each.value.tag_ids
  auto_add_monitors              = each.value.auto_add_monitors
  monitor_sort                   = each.value.monitor_sort != null ? each.value.monitor_sort : var.psp_defaults.monitor_sort
  custom_domain                  = each.value.custom_domain
  homepage_link                  = each.value.homepage_link
  ga_code                        = each.value.ga_code
  icon                           = each.value.icon
  logo                           = each.value.logo
  password                       = each.value.password
  status                         = each.value.status
  subscription                   = each.value.subscription != null ? each.value.subscription : var.psp_defaults.subscription
  hide_url_links                 = each.value.hide_url_links != null ? each.value.hide_url_links : var.psp_defaults.hide_url_links
  no_index                       = each.value.no_index != null ? each.value.no_index : var.psp_defaults.no_index
  show_cookie_bar                = each.value.show_cookie_bar != null ? each.value.show_cookie_bar : var.psp_defaults.show_cookie_bar
  share_analytics_consent        = each.value.share_analytics_consent != null ? each.value.share_analytics_consent : var.psp_defaults.share_analytics_consent
  use_small_cookie_consent_modal = each.value.use_small_cookie_consent_modal != null ? each.value.use_small_cookie_consent_modal : var.psp_defaults.use_small_cookie_consent_modal
  custom_settings                = each.value.custom_settings != null ? each.value.custom_settings : var.psp_defaults.custom_settings
}

################################################################################
# Public status page announcements
################################################################################

# https://registry.terraform.io/providers/uptimerobot/uptimerobot/1.15.0/docs/resources/psp_announcement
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
