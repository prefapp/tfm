<!-- BEGIN_TF_DOCS -->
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

## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.7.0 |
| <a name="requirement_ovh"></a> [ovh](#requirement\_ovh) | >= 2.20.0, < 3.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_ovh"></a> [ovh](#provider\_ovh) | 2.26.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [ovh_iam_policy.dns](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/iam_policy) | resource |
| [ovh_me_api_oauth2_client.this](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/me_api_oauth2_client) | resource |
| [ovh_okms_secret.credentials](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/okms_secret) | resource |
| [ovh_domain_zone.this](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/domain_zone) | data source |
| [ovh_me_api_oauth2_client.existing](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/me_api_oauth2_client) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_allowed_actions"></a> [allowed\_actions](#input\_allowed\_actions) | IAM actions granted on the zone. Wildcards are not accepted. The default is the minimum set an external DNS controller needs to read and write records. | `list(string)` | <pre>[<br/>  "dnsZone:apiovh:get",<br/>  "dnsZone:apiovh:soa/get",<br/>  "dnsZone:apiovh:record/get",<br/>  "dnsZone:apiovh:record/create",<br/>  "dnsZone:apiovh:record/edit",<br/>  "dnsZone:apiovh:record/delete",<br/>  "dnsZone:apiovh:refresh"<br/>]</pre> | no |
| <a name="input_client_id"></a> [client\_id](#input\_client\_id) | Client ID of an existing OAuth2 service account. Required when manage\_identity is false. | `string` | `null` | no |
| <a name="input_client_secret"></a> [client\_secret](#input\_client\_secret) | Client secret of an existing service account. Only needed to publish it to OKMS when manage\_identity is false. | `string` | `null` | no |
| <a name="input_endpoint"></a> [endpoint](#input\_endpoint) | OVHcloud API endpoint name stored in the published secret. | `string` | `"ovh-eu"` | no |
| <a name="input_identity_urn"></a> [identity\_urn](#input\_identity\_urn) | IAM identity URN of the existing service account. Only used when manage\_identity is false. When null it is read from client\_id with the ovh\_me\_api\_oauth2\_client data source, which needs read access to OAuth2 clients. | `string` | `null` | no |
| <a name="input_import_existing"></a> [import\_existing](#input\_import\_existing) | IDs of resources that already exist and must be adopted into the state instead of created.<br/>client\_id adopts the service account (only with manage\_identity = true) and policy\_id adopts the<br/>IAM policy (only with manage\_policy = true). The configuration must match the existing resource,<br/>otherwise the plan proposes an update. | <pre>object({<br/>    client_id = optional(string)<br/>    policy_id = optional(string)<br/>  })</pre> | `{}` | no |
| <a name="input_manage_identity"></a> [manage\_identity](#input\_manage\_identity) | true (default): the module owns the OAuth2 service account, creating it or adopting it through<br/>import\_existing.client\_id. false: the service account already exists and is only referenced<br/>through client\_id. | `bool` | `true` | no |
| <a name="input_manage_policy"></a> [manage\_policy](#input\_manage\_policy) | Manage the IAM policy that grants allowed\_actions on the zone to the service account. Set to false when the policy is created by someone else. | `bool` | `true` | no |
| <a name="input_okms_id"></a> [okms\_id](#input\_okms\_id) | OVHcloud Secret Manager (OKMS) service ID. Required when publish\_to\_okms is true. | `string` | `null` | no |
| <a name="input_policy_description"></a> [policy\_description](#input\_policy\_description) | Description of the IAM policy. Defaults to a generated text. When adopting an existing policy it must match the existing description, or the plan proposes an update. | `string` | `null` | no |
| <a name="input_policy_name"></a> [policy\_name](#input\_policy\_name) | Name of the IAM policy, which must be unique in the account. Defaults to service\_account\_name. | `string` | `null` | no |
| <a name="input_publish_to_okms"></a> [publish\_to\_okms](#input\_publish\_to\_okms) | Publish the service account credentials as a new secret in OVHcloud Secret Manager (OKMS). The path must be new, because ovh\_okms\_secret cannot be imported. | `bool` | `true` | no |
| <a name="input_secret_path"></a> [secret\_path](#input\_secret\_path) | OKMS path of the credentials secret. Required when publish\_to\_okms is true and immutable after creation. | `string` | `null` | no |
| <a name="input_service_account_description"></a> [service\_account\_description](#input\_service\_account\_description) | Description of the OAuth2 service account. Defaults to a generated text. | `string` | `null` | no |
| <a name="input_service_account_name"></a> [service\_account\_name](#input\_service\_account\_name) | Name of the OAuth2 service account. It is also the default name of the IAM policy. | `string` | n/a | yes |
| <a name="input_zone_name"></a> [zone\_name](#input\_zone\_name) | Name of the existing DNS zone the identity gets access to, for example example.com. | `string` | n/a | yes |
| <a name="input_zone_urn"></a> [zone\_urn](#input\_zone\_urn) | IAM URN of the zone. When null it is read with the ovh\_domain\_zone data source, which needs read access to the zone. Pass the zone\_urn output of ovh-dns-zone to avoid that read. | `string` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_allowed_actions"></a> [allowed\_actions](#output\_allowed\_actions) | IAM actions granted on the zone. |
| <a name="output_client_id"></a> [client\_id](#output\_client\_id) | Client ID of the OAuth2 service account. |
| <a name="output_identity_urn"></a> [identity\_urn](#output\_identity\_urn) | IAM identity URN of the service account. |
| <a name="output_okms_secret_path"></a> [okms\_secret\_path](#output\_okms\_secret\_path) | OKMS path of the published credentials, or null when publish\_to\_okms is false. |
| <a name="output_policy_id"></a> [policy\_id](#output\_policy\_id) | ID of the IAM policy, or null when manage\_policy is false. |
| <a name="output_zone_urn"></a> [zone\_urn](#output\_zone\_urn) | IAM URN of the zone the policy applies to. |

## Lifecycle and Security Notes

- The client secret is stored in the Terraform state when the module creates the service account and `publish_to_okms` is true. The published OKMS secret contains the same value. Use an encrypted backend with tightly restricted access.
- When `publish_to_okms` is false the client secret is discarded and never stored. Switching `publish_to_okms` from false to true later creates a new OAuth2 client to obtain a new secret, which invalidates the previous one.
- An OAuth2 client created outside this module does not expose its secret through the API. Adopting it with `import_existing.client_id` therefore leaves the secret empty, and the module refuses to publish an empty secret. To publish it, pass `client_secret` with `manage_identity = false`, or let the module create the client.
- With OVH provider 2.21.0, `ovh_okms_secret` has no import support. The configured `secret_path` must be new and unused, and it is immutable after creation. Destroying the Terraform resource deletes the secret.
- The `import` blocks are skipped unless the matching ID is set and are a no-op once the resource is in the state, so they can stay in the configuration.
- `allowed_actions` is a list and its order is preserved. The default order is the one used in the examples; if the provider reports a difference when adopting a policy, align the order with the existing policy.
- The policy name must be unique in the OVHcloud account. Use a name that includes the owner of the identity, because the account can be shared.
- Removing the policy takes the access away immediately. Removing the service account invalidates its credentials.
- Importing an existing OAuth2 client and IAM policy has not been verified end to end against a real account. Always review the first plan and expect only `import` entries and no other change.
- Provider constraints are declared in `versions.tf`. The repository does not commit `.terraform.lock.hcl`. The module does not configure the `ovh` provider; credentials come from the caller or the provider's normal environment configuration.

## Examples

The examples are `terraform.tfvars.json` files, because this module is a root and cannot be called from another module. Run them from the module directory with `-var-file`. The format matches the `terraform.tfvars.json` that Firestartr writes from a claim's `values`:

- [Managed identity](https://github.com/prefapp/tfm/tree/main/modules/ovh-dns-access/_examples/managed-identity) — create the service account, the policy and the secret.
- [Adopt existing](https://github.com/prefapp/tfm/tree/main/modules/ovh-dns-access/_examples/adopt-existing) — adopt a service account and a policy that already exist.
- [Existing identity](https://github.com/prefapp/tfm/tree/main/modules/ovh-dns-access/_examples/existing-identity) — reference an identity created elsewhere and manage only its policy.

## Resources

- **OVH Terraform Provider**: [`ovh_me_api_oauth2_client`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/me_api_oauth2_client)
- **OVH Terraform Provider**: [`ovh_iam_policy`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/iam_policy)
- **OVH Terraform Provider**: [`ovh_okms_secret`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/okms_secret)
- **OVH Terraform Provider**: [`ovh_domain_zone` data source](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/domain_zone)

## Support

For questions about this module, use the repository issue tracker or the owning infrastructure team.
<!-- END_TF_DOCS -->