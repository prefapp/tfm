locals {
  zone_urn = var.zone_urn != null ? var.zone_urn : try(data.ovh_domain_zone.this[0].urn, null)

  identity_urn = var.manage_identity ? ovh_me_api_oauth2_client.this[0].identity : (
    var.identity_urn != null ? var.identity_urn : try(data.ovh_me_api_oauth2_client.existing[0].identity, null)
  )

  client_id     = var.manage_identity ? ovh_me_api_oauth2_client.this[0].client_id : var.client_id
  client_secret = var.manage_identity ? ovh_me_api_oauth2_client.this[0].client_secret : var.client_secret

  policy_name        = coalesce(var.policy_name, var.service_account_name)
  policy_description = coalesce(var.policy_description, "DNS record management on ${var.zone_name} for ${var.service_account_name}")
}

data "ovh_domain_zone" "this" {
  count = var.zone_urn == null ? 1 : 0

  name = var.zone_name
}

data "ovh_me_api_oauth2_client" "existing" {
  count = !var.manage_identity && var.identity_urn == null ? 1 : 0

  client_id = var.client_id

  lifecycle {
    precondition {
      condition     = var.client_id != null
      error_message = "client_id is required when manage_identity is false."
    }
  }
}

# Adopt resources that already exist. Each block is skipped unless the matching ID is provided and
# is a no-op once the resource is in the state.
import {
  for_each = var.manage_identity && var.import_existing.client_id != null ? { client = var.import_existing.client_id } : {}

  to = ovh_me_api_oauth2_client.this[0]
  id = each.value
}

import {
  for_each = var.manage_policy && var.import_existing.policy_id != null ? { policy = var.import_existing.policy_id } : {}

  to = ovh_iam_policy.dns[0]
  id = each.value
}

resource "ovh_me_api_oauth2_client" "this" {
  count = var.manage_identity ? 1 : 0

  name        = var.service_account_name
  description = coalesce(var.service_account_description, "DNS access to ${var.zone_name}")
  flow        = "CLIENT_CREDENTIALS"

  # The secret is only kept in the state when it has to be published. Turning this back to false
  # later creates a new client to obtain a new secret.
  discard_client_secret = !var.publish_to_okms
}

resource "ovh_iam_policy" "dns" {
  count = var.manage_policy ? 1 : 0

  name        = local.policy_name
  description = local.policy_description
  identities  = [local.identity_urn]
  resources   = [local.zone_urn]
  allow       = var.allowed_actions

  lifecycle {
    precondition {
      condition     = local.zone_urn != null
      error_message = "The zone URN could not be resolved. Check zone_name or set zone_urn."
    }

    precondition {
      condition     = local.identity_urn != null
      error_message = "The identity URN could not be resolved. Set client_id or identity_urn."
    }
  }
}

resource "ovh_okms_secret" "credentials" {
  count = var.publish_to_okms ? 1 : 0

  okms_id = var.okms_id
  path    = var.secret_path

  metadata = {
    custom_metadata = {
      zone       = var.zone_name
      identity   = var.service_account_name
      managed_by = "ovh-dns-access"
    }
  }

  version = {
    data = jsonencode({
      client_id     = local.client_id
      client_secret = local.client_secret
      endpoint      = var.endpoint
    })
  }

  lifecycle {
    precondition {
      condition     = var.okms_id != null && var.secret_path != null
      error_message = "okms_id and secret_path are required when publish_to_okms is true."
    }

    precondition {
      condition     = local.client_id != null && local.client_secret != null && local.client_secret != ""
      error_message = "There is no client secret to publish. An existing service account does not expose its secret: pass client_secret, create the service account with this module, or set publish_to_okms to false."
    }
  }
}
