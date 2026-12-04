# The zone is read, never created or imported. If the credentials of the caller have not been granted
# access to it, the plan fails here, before anything is changed.
data "ovh_domain_zone" "this" {
  name = var.zone_name
}

resource "ovh_domain_zone_record" "this" {
  for_each = var.records

  zone      = data.ovh_domain_zone.this.name
  subdomain = each.value.subdomain
  fieldtype = each.value.fieldtype
  target    = each.value.target
  ttl       = each.value.ttl
}
