<!-- BEGIN_TF_DOCS -->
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

## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.7.0 |
| <a name="requirement_ovh"></a> [ovh](#requirement\_ovh) | >= 2.20.0, < 3.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_ovh"></a> [ovh](#provider\_ovh) | >= 2.20.0, < 3.0.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [ovh_domain_zone.this](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/domain_zone) | resource |
| [ovh_domain_zone_record.this](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/domain_zone_record) | resource |
| [ovh_iam_policy.dns](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/iam_policy) | resource |
| [ovh_me_api_oauth2_client.dns](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/me_api_oauth2_client) | resource |
| [ovh_okms_secret.credentials](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/okms_secret) | resource |
| [ovh_domain_zone.adopted](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/domain_zone) | data source |
| [ovh_me.account](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/me) | data source |
| [ovh_order_cart.cart](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/order_cart) | data source |
| [ovh_order_cart_product_plan.zone](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/order_cart_product_plan) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_additional_identity_urns"></a> [additional\_identity\_urns](#input\_additional\_identity\_urns) | IAM identity URNs that receive the same access as the service account created by this module, for example a service account that already exists. Format: urn:v1:<region>:identity:credential:<account>/oauth2-<client\_id>. | `list(string)` | `[]` | no |
| <a name="input_allowed_actions"></a> [allowed\_actions](#input\_allowed\_actions) | IAM actions granted on the zone. Wildcards are not accepted. The default is the minimum set an external DNS controller needs to read and write records. | `list(string)` | <pre>[<br/>  "dnsZone:apiovh:get",<br/>  "dnsZone:apiovh:soa/get",<br/>  "dnsZone:apiovh:record/get",<br/>  "dnsZone:apiovh:record/create",<br/>  "dnsZone:apiovh:record/edit",<br/>  "dnsZone:apiovh:record/delete",<br/>  "dnsZone:apiovh:refresh"<br/>]</pre> | no |
| <a name="input_create_zone"></a> [create\_zone](#input\_create\_zone) | false (default): the zone must already exist in the OVHcloud account. It is imported into the<br/>state and nothing is ordered. true: the zone is created through the OVHcloud order workflow,<br/>which needs a default payment method and permissions to place orders. | `bool` | `false` | no |
| <a name="input_endpoint"></a> [endpoint](#input\_endpoint) | OVHcloud API endpoint name stored in the secret. | `string` | `"ovh-eu"` | no |
| <a name="input_okms_id"></a> [okms\_id](#input\_okms\_id) | OVHcloud Secret Manager (OKMS) service ID where the credentials secret is created. | `string` | n/a | yes |
| <a name="input_ovh_subsidiary"></a> [ovh\_subsidiary](#input\_ovh\_subsidiary) | OVHcloud subsidiary used to order the zone. Only used when create\_zone is true; defaults to the subsidiary of the authenticated account. | `string` | `null` | no |
| <a name="input_policy_description"></a> [policy\_description](#input\_policy\_description) | Description of the IAM policy. Defaults to a generated text. | `string` | `null` | no |
| <a name="input_policy_name"></a> [policy\_name](#input\_policy\_name) | Name of the IAM policy, which must be unique in the account. Defaults to the service account name. | `string` | `null` | no |
| <a name="input_records"></a> [records](#input\_records) | DNS records of the zone managed by this module, indexed by a name of your choice that identifies<br/>each record in the state. Adding an entry creates the record, changing it updates the record and<br/>removing it deletes the record. subdomain is the record name relative to the zone and can be an<br/>empty string for the apex. ttl defaults to the zone TTL and must be at least 60 when set. | <pre>map(object({<br/>    subdomain = string<br/>    fieldtype = string<br/>    target    = string<br/>    ttl       = optional(number)<br/>  }))</pre> | `{}` | no |
| <a name="input_secret_path"></a> [secret\_path](#input\_secret\_path) | OKMS path of the credentials secret. Defaults to dns/<zone\_name with dots replaced by dashes>/service-account. It must be new and is immutable after creation. Zones such as a.b.example.com and a-b.example.com derive the same default, so set this explicitly for the second one. | `string` | `null` | no |
| <a name="input_service_account_description"></a> [service\_account\_description](#input\_service\_account\_description) | Description of the OAuth2 service account. Defaults to a generated text. | `string` | `null` | no |
| <a name="input_service_account_name"></a> [service\_account\_name](#input\_service\_account\_name) | Name of the OAuth2 service account, which must be unique in the account. Defaults to dns-manager-<zone\_name with dots replaced by dashes>. Zones such as a.b.example.com and a-b.example.com derive the same default, so set this explicitly for the second one. | `string` | `null` | no |
| <a name="input_zone_name"></a> [zone\_name](#input\_zone\_name) | Name of the DNS zone, for example example.com. It is adopted when it exists and ordered when create\_zone is true. | `string` | n/a | yes |
| <a name="input_zone_template"></a> [zone\_template](#input\_zone\_template) | Template of the zone when it is created: stub (only NS records), basic, minimized or redirect. Ignored when the zone is imported. Changing it later is ignored by this module; it would replace the zone. | `string` | `"stub"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_allowed_actions"></a> [allowed\_actions](#output\_allowed\_actions) | IAM actions granted on the zone. |
| <a name="output_client_id"></a> [client\_id](#output\_client\_id) | Client ID of the OAuth2 service account. |
| <a name="output_dnssec_supported"></a> [dnssec\_supported](#output\_dnssec\_supported) | Whether DNSSEC is supported by the zone. |
| <a name="output_identity_urn"></a> [identity\_urn](#output\_identity\_urn) | IAM identity URN of the service account created by this module. |
| <a name="output_name_servers"></a> [name\_servers](#output\_name\_servers) | Name servers that host the DNS zone. |
| <a name="output_okms_secret_path"></a> [okms\_secret\_path](#output\_okms\_secret\_path) | OKMS path of the credentials secret. |
| <a name="output_policy_id"></a> [policy\_id](#output\_policy\_id) | ID of the IAM policy. |
| <a name="output_records"></a> [records](#output\_records) | Records managed by this module, indexed by the keys of the records variable. |
| <a name="output_service_account_name"></a> [service\_account\_name](#output\_service\_account\_name) | Name of the OAuth2 service account. |
| <a name="output_zone_imported"></a> [zone\_imported](#output\_zone\_imported) | true when the zone was adopted from an existing one, false when this module ordered it. |
| <a name="output_zone_name"></a> [zone\_name](#output\_zone\_name) | Name of the DNS zone. |
| <a name="output_zone_urn"></a> [zone\_urn](#output\_zone\_urn) | IAM URN of the DNS zone, the resource of the IAM policy. |

## Lifecycle and Security Notes

- The `import` block is skipped when `create_zone` is true and is a no-op once the zone is in the state, so it can stay in the configuration. With `create_zone = false`, a `ovh_domain_zone` data source also reads the zone on every plan, so a zone deleted outside Terraform makes the plan fail instead of being ordered again. This needs the `dnsZone:apiovh:get` permission that adoption already requires.
- The zone has `prevent_destroy`, because deleting it goes through the order termination workflow and cannot be undone. A `destroy` of the whole configuration therefore fails; remove the zone from the state first if it must be released.
- `plan` and `ovh_subsidiary` of the zone are excluded from change detection, so an adopted zone never plans a replacement. `zone_template` is only used when the zone is created.
- The client secret is stored in the Terraform state, and the OKMS secret contains the same value. Use an encrypted backend with tightly restricted access.
- With OVH provider 2.21.0, `ovh_okms_secret` has no import support. The `secret_path` must be new and unused, and it is immutable after creation. Destroying the Terraform resource deletes the secret.
- `additional_identity_urns` only adds identities to the policy. They keep their own credentials, which this module never reads or publishes: the secret holds the credentials of the service account created here.
- Names must be unique in the OVHcloud account, which can be shared. The defaults include the zone name for that reason.
- Removing the policy takes the access away immediately. Removing the service account invalidates its credentials.
- Adopting a zone has not been verified end to end against a real account, and the OpenTofu mock provider cannot cover `import`. Always review the first plan and expect a single `import` and no other change besides the records you declared.
- Provider constraints are declared in `versions.tf`. The repository does not commit `.terraform.lock.hcl`. The module does not configure the `ovh` provider; credentials come from the caller or the provider's normal environment configuration.

## Examples

The examples are `terraform.tfvars.json` files, because this module is a root and cannot be called from another module. Run them from the module directory with `-var-file`. The format matches the `terraform.tfvars.json` that Firestartr writes from a claim's `values`:

- [Adopt zone](https://github.com/prefapp/tfm/tree/main/modules/ovh-dns/_examples/adopt-zone) — adopt an existing zone, manage two records and create the access.
- [Order zone](https://github.com/prefapp/tfm/tree/main/modules/ovh-dns/_examples/order-zone) — order a new zone and grant access to an existing service account.

## Resources

- **OVH Terraform Provider**: [`ovh_domain_zone`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/domain_zone)
- **OVH Terraform Provider**: [`ovh_domain_zone_record`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/domain_zone\_record)
- **OVH Terraform Provider**: [`ovh_me_api_oauth2_client`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/me_api_oauth2_client)
- **OVH Terraform Provider**: [`ovh_iam_policy`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/iam_policy)
- **OVH Terraform Provider**: [`ovh_okms_secret`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/okms_secret)

## Support

For questions about this module, use the repository issue tracker or the owning infrastructure team.
<!-- END_TF_DOCS -->