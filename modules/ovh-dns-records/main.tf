# The zone is read, never created or imported. If the credentials of the caller have not been granted
# access to it, the plan fails here, before anything is changed.
data "ovh_domain_zone" "this" {
  name = var.zone_name
}

# The provider leaves the subdomain out of the request when it is empty, so moving a record in place to
# the apex (subdomain "") would be accepted and silently not applied, and every following plan would show
# the same change again. That change recreates the record instead: the trigger changes only when the
# subdomain becomes or stops being empty, so any other update stays in place. The ttl needs nothing
# similar: the provider sends 0 when it is not set, which OVHcloud reads as "use the zone TTL".
resource "terraform_data" "update_guard" {
  for_each = var.records

  input = {
    apex = each.value.subdomain == ""
  }
}

resource "ovh_domain_zone_record" "this" {
  for_each = var.records

  zone      = data.ovh_domain_zone.this.name
  subdomain = each.value.subdomain
  fieldtype = each.value.fieldtype
  target    = each.value.target
  ttl       = each.value.ttl

  lifecycle {
    replace_triggered_by = [terraform_data.update_guard[each.key]]
  }
}
