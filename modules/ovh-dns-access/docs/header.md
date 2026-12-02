# **OVHcloud DNS Access Terraform Module**

## Overview

This module creates the access an external DNS controller, such as `external-dns`, needs to manage the records of one existing OVHcloud DNS zone. It creates three things:

- **A service account** dedicated to the zone: an OAuth2 client with the `CLIENT_CREDENTIALS` flow, named `dns-manager-<zone>` by default.
- **An IAM policy** that grants `allowed_actions` on that zone, and only on that zone. It applies to the new service account and, optionally, to other identities such as a service account that already exists (`additional_identity_urns`).
- **A credentials secret** in OVHcloud Secret Manager (OKMS) with `client_id`, `client_secret` and `endpoint` as JSON. The OKMS service is `okms_id`. The path defaults to `dns/<zone>/service-account` and can be overridden with `secret_path`.

The zone itself is never created or changed here. It is referenced by `zone_name`, or by `zone_urn` when it comes from another module such as `ovh-dns-zone`.

## Key Features

- **Least privilege by construction**: the policy targets the URN of a single zone, and `allowed_actions` rejects wildcards and anything that is not a `dnsZone:apiovh:*` action.
- **Specific names by default**: the service account, the policy and the secret path derive from the zone, so they stay unique in a shared account. Each one can be overridden.
- **Several identities, one policy**: `additional_identity_urns` gives the same access to identities that already exist, without creating or changing them.
- **Credentials delivered through OKMS**: the secret is created in the OKMS service you choose.

## Basic Usage

```hcl
module "ovh_dns_access" {
  source = "git::https://github.com/prefapp/tfm.git//modules/ovh-dns-access?ref=ovh-dns-access-v0.1.0"

  zone_name = "example.com"
  okms_id   = "00000000-0000-0000-0000-000000000000"
}
```

### Also grant access to an existing service account

```hcl
module "ovh_dns_access" {
  source = "git::https://github.com/prefapp/tfm.git//modules/ovh-dns-access?ref=ovh-dns-access-v0.1.0"

  zone_name   = "example.com"
  okms_id     = "00000000-0000-0000-0000-000000000000"
  secret_path = "dns/example/ovh"

  additional_identity_urns = [
    "urn:v1:eu:identity:credential:account-ovh/oauth2-EU.0000000000000000",
  ]
}
```

## Permissions

The credentials that run this module need:

| Operation | OVHcloud permissions needed |
|---|---|
| Create the service account and the policy | Account-level IAM permissions to create OAuth2 clients and policies. These actions apply to the whole account and cannot be restricted by name or prefix. |
| Create the secret | Permission to create secrets in the OKMS service. |
| Read the zone (`zone_urn = null`) | Read access to the zone. Pass `zone_urn` to avoid it. |

The policy created by this module is scoped to one zone, but **creating** policies and OAuth2 clients is not: it is an account-wide capability. Run this module with a dedicated, tightly controlled credential.
