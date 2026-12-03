locals {
  zone_slug = replace(var.zone_name, ".", "-")

  service_account_name = coalesce(var.service_account_name, "dns-manager-${local.zone_slug}")
  secret_path          = coalesce(var.secret_path, "dns/${local.zone_slug}/service-account")

  policy_name        = coalesce(var.policy_name, local.service_account_name)
  policy_description = coalesce(var.policy_description, "DNS record management on ${var.zone_name}")

  identities = distinct(concat(
    [ovh_me_api_oauth2_client.dns.identity],
    var.additional_identity_urns,
  ))

  ordering = var.create_zone ? 1 : 0

  # In import mode the order is never placed, so no cart is opened and no order permissions are
  # needed. The plan block is a required argument of the resource, so literal placeholders are
  # supplied; lifecycle.ignore_changes keeps them from ever being compared with the real zone.
  plan_duration     = var.create_zone ? data.ovh_order_cart_product_plan.zone[0].selected_price[0].duration : "P1Y"
  plan_pricing_mode = var.create_zone ? data.ovh_order_cart_product_plan.zone[0].selected_price[0].pricing_mode : "default"
  subsidiary        = var.create_zone ? data.ovh_order_cart.cart[0].ovh_subsidiary : coalesce(var.ovh_subsidiary, "ES")
}

# ---------------------------------------------------------------------------------------------
# Zone: adopted when it exists, ordered when create_zone is true
# ---------------------------------------------------------------------------------------------

data "ovh_me" "account" {
  count = local.ordering
}

data "ovh_order_cart" "cart" {
  count = local.ordering

  ovh_subsidiary = coalesce(var.ovh_subsidiary, data.ovh_me.account[0].ovh_subsidiary)
}

data "ovh_order_cart_product_plan" "zone" {
  count = local.ordering

  cart_id        = data.ovh_order_cart.cart[0].id
  price_capacity = "renew"
  product        = "dns"
  plan_code      = "zone"
}

# Fails the plan when an adopted zone no longer exists. Without it, a zone deleted outside
# Terraform is dropped from the state on refresh and the next apply would order it again, because
# the import block is skipped for resources already in the state and prevent_destroy does not
# block a creation.
data "ovh_domain_zone" "adopted" {
  count = var.create_zone ? 0 : 1

  name = var.zone_name
}

# Adopts an existing zone. The block is a no-op once the zone is in the state, and it is skipped
# entirely when create_zone is true.
import {
  for_each = var.create_zone ? {} : { zone = var.zone_name }

  to = ovh_domain_zone.this
  id = each.value
}

resource "ovh_domain_zone" "this" {
  ovh_subsidiary = local.subsidiary

  plan {
    duration     = local.plan_duration
    plan_code    = "zone"
    pricing_mode = local.plan_pricing_mode

    configuration {
      label = "zone"
      value = var.zone_name
    }

    configuration {
      label = "template"
      value = var.zone_template
    }
  }

  timeouts {
    create = "1h"
  }

  lifecycle {
    # Deleting a zone goes through the order termination workflow and cannot be undone, so this
    # module never destroys it. Remove the zone from the state first if it must be released.
    prevent_destroy = true
    ignore_changes  = [plan, ovh_subsidiary]

    # ignore_changes hides a changed zone_name, so records would keep targeting the old zone.
    postcondition {
      condition     = self.name == var.zone_name
      error_message = "zone_name no longer matches the managed zone. Create a separate module instance for another zone."
    }
  }
}

# ---------------------------------------------------------------------------------------------
# Records: created, updated and deleted with the entries of var.records
# ---------------------------------------------------------------------------------------------

resource "ovh_domain_zone_record" "this" {
  for_each = var.records

  zone      = ovh_domain_zone.this.name
  subdomain = each.value.subdomain
  fieldtype = each.value.fieldtype
  target    = each.value.target
  ttl       = each.value.ttl
}

# ---------------------------------------------------------------------------------------------
# Access: a dedicated service account, a zone-scoped policy and the credentials secret
# ---------------------------------------------------------------------------------------------

resource "ovh_me_api_oauth2_client" "dns" {
  name        = local.service_account_name
  description = coalesce(var.service_account_description, "DNS record management on ${var.zone_name}")
  flow        = "CLIENT_CREDENTIALS"
}

resource "ovh_iam_policy" "dns" {
  name        = local.policy_name
  description = local.policy_description
  identities  = local.identities
  resources   = [ovh_domain_zone.this.urn]
  allow       = var.allowed_actions
}

resource "ovh_okms_secret" "credentials" {
  okms_id = var.okms_id
  path    = local.secret_path

  metadata = {
    custom_metadata = {
      zone       = var.zone_name
      identity   = local.service_account_name
      managed_by = "ovh-dns"
    }
  }

  version = {
    data = jsonencode({
      client_id     = ovh_me_api_oauth2_client.dns.client_id
      client_secret = ovh_me_api_oauth2_client.dns.client_secret
      endpoint      = var.endpoint
    })
  }
}
