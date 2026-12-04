# The zone is read, never created or imported. If the credentials of the caller have not been granted
# access to it, the plan fails here, before anything is changed.
data "ovh_domain_zone" "this" {
  name = var.zone_name
}

# The provider only sends the fields that are not empty when it updates a record in place. Moving a
# record to the apex (subdomain "") or removing its ttl would then be accepted and silently not applied,
# and every following plan would show the same change again. Those two changes recreate the record
# instead: the trigger changes only when subdomain becomes or stops being empty, or when ttl is set or
# unset, so any other update stays in place.
resource "terraform_data" "update_guard" {
  for_each = var.records

  input = {
    apex        = each.value.subdomain == ""
    default_ttl = each.value.ttl == null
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
