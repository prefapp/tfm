# **OVHcloud DNS Access Terraform Root**

## Overview

This Terraform root gives an OAuth2 service account the minimum access it needs to manage the records of one existing OVHcloud DNS zone, for example for an `external-dns` controller. It manages three things, each one optional:

- **The service account**: an OAuth2 client with the `CLIENT_CREDENTIALS` flow (`manage_identity`).
- **The IAM policy**: grants `allowed_actions` on the zone, and only on that zone, to the service account (`manage_policy`).
- **The credentials secret**: publishes `client_id`, `client_secret` and `endpoint` as JSON to OVHcloud Secret Manager (`publish_to_okms`).

The zone itself is never created or changed here. It is referenced by `zone_name`, or by `zone_urn` when it comes from another module such as `ovh-dns-zone`.

Any resource that already exists can be adopted into the state with `import_existing` instead of being created.

## Key Features

- **Least privilege by construction**: the policy targets the URN of a single zone, and `allowed_actions` rejects wildcards and anything that is not a `dnsZone:apiovh:*` action.
- **Adoption of existing resources**: the OAuth2 client and the IAM policy can be imported with `import_existing`.
- **Works with identities created by someone else**: with `manage_identity = false` and `manage_policy = false` the module only publishes credentials, and with `publish_to_okms = false` it manages only what it is told to.
- **Secret kept out of the state when unused**: the client secret is discarded unless it has to be published.

## Basic Usage

This module is a **Terraform root**, not a child module. It declares `import` blocks, which Terraform and OpenTofu only allow in the root module, so it cannot be called with a `module` block. Use it as the working directory, as Firestartr does when a claim uses a remote module source, or initialize a working directory from it:

```sh
tofu init -from-module="git::https://github.com/prefapp/tfm.git//modules/ovh-dns-access?ref=ovh-dns-access-v0.1.0"
tofu plan -var-file=terraform.tfvars.json
```

### Create the identity, the policy and the secret

```hcl
zone_name            = "example.com"
service_account_name = "example-external-dns"
okms_id              = "00000000-0000-0000-0000-000000000000"
secret_path          = "dns/example/external-dns/ovh"
```

### Adopt an identity and a policy that already exist

```hcl
zone_name            = "example.com"
service_account_name = "example-external-dns"
publish_to_okms      = false

import_existing = {
  client_id = "EU.0000000000000000"
  policy_id = "00000000-0000-0000-0000-000000000001"
}
```

The configuration must match the existing resources (`service_account_name`, `service_account_description`, `policy_name`, `policy_description` and `allowed_actions`). Otherwise the plan proposes an update, which needs write permissions.

### Reference an identity created elsewhere

```hcl
zone_name            = "example.com"
service_account_name = "example-external-dns"
manage_identity      = false
client_id            = "EU.0000000000000000"
identity_urn         = "urn:v1:eu:identity:credential:account-ovh/oauth2-EU.0000000000000000"
publish_to_okms      = false
```

## Permissions

What the credentials running this root need depends on the mode:

| Mode | OVHcloud permissions needed |
|---|---|
| Create identity and policy | Account-level IAM permissions to create OAuth2 clients and policies. These actions apply to the whole account and cannot be restricted by name or prefix. |
| Adopt identity and policy | Read access to the OAuth2 client and to the policy, to import and refresh them. Nothing is written while the plan shows no change. |
| Reference identity and policy (`manage_identity = false`, `manage_policy = false`) | None for IAM. Pass `identity_urn` and `zone_urn` to avoid reading them. |
| Publish to OKMS | Permission to create secrets in the OKMS service. |
| Read the zone (`zone_urn = null`) | Read access to the zone. |

The permissions listed for adoption are inferred from the operations the provider performs and have not been verified against a real account.

The policy created by this module is scoped to one zone, but **creating** policies and OAuth2 clients is not: it is an account-wide capability. Run the creating mode with a dedicated, tightly controlled credential.
