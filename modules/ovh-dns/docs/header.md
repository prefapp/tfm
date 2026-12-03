# **OVHcloud DNS Terraform Root**

## Overview

This Terraform root manages one OVHcloud DNS zone end to end. It handles five things:

- **The zone**: an existing zone is adopted by default with an `import` block and nothing is ordered. With `create_zone = true` the zone is ordered instead. The module never destroys it.
- **The records**: the entries of `records` are created, updated and deleted as Terraform resources.
- **A dedicated service account** for the zone: an OAuth2 client with the `CLIENT_CREDENTIALS` flow, named `dns-manager-<zone>` by default.
- **An IAM policy** that grants `allowed_actions` on the zone, and only on that zone, to the new service account and, optionally, to other identities such as a service account that already exists (`additional_identity_urns`).
- **A credentials secret** in OVHcloud Secret Manager (OKMS) with `client_id`, `client_secret` and `endpoint` as JSON. The OKMS service is `okms_id`. The path defaults to `dns/<zone>/service-account` and `secret_path` overrides it.

## Key Features

- **Adopt or create**: a zone that already exists is brought under Terraform without any order, and a new one can be created on request.
- **Declarative records**: a `records` map describes the records the module owns. Removing an entry deletes the record.
- **Least privilege by construction**: the policy targets the URN of the zone, and `allowed_actions` rejects wildcards and anything that is not a `dnsZone:apiovh:*` action.
- **Specific names by default**: the service account, the policy and the secret path derive from the zone, so they stay unique in a shared account. Each one can be overridden.
- **Several identities, one policy**: `additional_identity_urns` gives the same access to identities that already exist.

## Basic Usage

This module is a **Terraform root**, not a child module. It declares an `import` block, which Terraform and OpenTofu only allow in the root module, so it cannot be called with a `module` block. Use it as the working directory, as Firestartr does when a claim uses a remote module source, or initialize a working directory from it:

```sh
tofu init -from-module="git::https://github.com/prefapp/tfm.git//modules/ovh-dns?ref=ovh-dns-v0.1.0"
tofu plan -var-file=terraform.tfvars.json
```

### Adopt a zone, manage two records and create the access

```hcl
zone_name = "example.com"
okms_id   = "00000000-0000-0000-0000-000000000000"

records = {
  www = {
    subdomain = "www"
    fieldtype = "CNAME"
    target    = "example.com."
  }
  spf = {
    subdomain = ""
    fieldtype = "TXT"
    target    = "\"v=spf1 -all\""
    ttl       = 3600
  }
}
```

### Order the zone and also grant access to an existing service account

```hcl
zone_name   = "example.com"
create_zone = true
okms_id     = "00000000-0000-0000-0000-000000000000"

additional_identity_urns = [
  "urn:v1:eu:identity:credential:account-ovh/oauth2-EU.0000000000000000",
]
```

## Records

- `records` is a map. The key is a name of your choice that identifies the record in the state, so renaming a key replaces the record.
- Changing `target` or `ttl` of a record updates it in place, and so does changing its `subdomain`. Changing its `fieldtype` replaces it: the old record is deleted and a new one is created, which momentarily leaves the name without a record.
- Only the records declared here are managed. Records that already exist in the zone are left alone, and declaring a record that already exists creates a duplicate or fails, depending on its type.
- A controller such as `external-dns` writes records in the same zone with the access this module creates. Do not declare in `records` the names that the controller owns, because each one would overwrite the other.
- Creating, updating or deleting a record triggers a zone refresh. The credentials that run this module therefore need the record permissions and `dnsZone:apiovh:refresh` on the zone, not only the IAM permissions listed below.
- Do not mix this module with `ovh_domain_zone_import`, which controls the whole zone at once. Changing the text format of the zone in the OVHcloud console changes the record IDs, so avoid editing the managed records there.

## Permissions

The credentials that run this module need:

| Operation | Resource | OVHcloud actions needed |
|---|---|---|
| Adopt the zone (`create_zone = false`) | The zone | `dnsZone:apiovh:get` |
| Order the zone (`create_zone = true`) | The account | A default payment method and permissions to place orders. |
| Manage records | The zone | `dnsZone:apiovh:record/create`, `dnsZone:apiovh:record/get`, `dnsZone:apiovh:record/edit`, `dnsZone:apiovh:record/delete` and `dnsZone:apiovh:refresh` |
| Create, read, update and delete the service account | The account | `account:apiovh:me/api/oauth2/client/create`, `account:apiovh:me/api/oauth2/client/get`, `account:apiovh:me/api/oauth2/client/edit` and `account:apiovh:me/api/oauth2/client/delete` |
| Create, read, update and delete the policy | The account | `account:apiovh:iam/policy/create`, `account:apiovh:iam/policy/get`, `account:apiovh:iam/policy/edit` and `account:apiovh:iam/policy/delete` |
| Create, read and delete the secret | The OKMS service | `okms:apiovh:secret/create`, `okms:apiovh:secret/get` and `okms:apiovh:secret/delete` |

The read actions (`get`) are needed on every run, because the provider reads each resource back to refresh the state; without them a `plan` fails even if nothing changes. These actions were checked by running the module with a credential that held only them. Updating in place was not exercised for the secret (for example when its content changes), which may need `okms:apiovh:secret/update`, nor for the service account, whose name and description are updated through `account:apiovh:me/api/oauth2/client/edit` according to the OVHcloud API reference.

The policy created by this module is scoped to one zone, but **creating** policies and OAuth2 clients is not: these are account-wide capabilities that cannot be restricted by name or prefix. Whoever holds `account:apiovh:iam/policy/create` or `account:apiovh:iam/policy/edit` can grant themselves any other permission, so it is effectively an administrator credential. Run this module with a dedicated, tightly controlled one.
