<!-- BEGIN_TF_DOCS -->
# **OVHcloud DNS Zone Terraform Root**

## Overview

This Terraform root manages one OVHcloud DNS zone as a single, long-lived resource. It supports two modes, selected by `create_zone`:

- **Import (default, `create_zone = false`)**: the zone already exists in the OVHcloud account. The root adopts it into the Terraform state with an `import` block. Nothing is ordered, no cart is opened and no payment method or order permission is needed.
- **Create (`create_zone = true`)**: the module orders the zone through the OVHcloud order workflow.

The module only owns the zone resource. It does not manage DNS records, which are expected to be created by other tools such as `external-dns`, and it does not manage IAM. Its `zone_urn` output is meant to be consumed by modules that grant access to the zone, such as `ovh-dns-access`.

## Key Features

- **Adopts existing zones by default**: safe for zones that were created by hand or by the OVHcloud control panel.
- **Optional creation**: the order is only placed when `create_zone = true`.
- **Never destroys the zone**: the resource carries `prevent_destroy`, because deleting a zone goes through the order termination workflow and cannot be undone.
- **Stable after adoption**: the `plan` block, which only matters when ordering, is excluded from change detection, so an adopted zone never plans a replacement.

## Basic Usage

This module is a **Terraform root**, not a child module. It declares an `import` block, which Terraform and OpenTofu only allow in the root module, so it cannot be called with a `module` block. Use it as the working directory, as Firestartr does when a claim uses a remote module source, or initialize a working directory from it:

```sh
tofu init -from-module="git::https://github.com/prefapp/tfm.git//modules/ovh-dns-zone?ref=ovh-dns-zone-v0.1.0"
tofu plan -var-file=terraform.tfvars.json
```

### Adopt an existing zone

```hcl
zone_name = "example.com"
```

### Order a new zone

```hcl
zone_name     = "example.com"
create_zone   = true
zone_template = "stub"
```

## Permissions

- **Import mode** needs read access to the zone (`dnsZone:apiovh:get`) for the credentials used by the provider.
- **Create mode** needs a default payment method on the account and permission to place orders. The order and termination routes are account-wide and cannot be restricted to a single product, so use a credential that is only available to the runs that create zones.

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
| [ovh_domain_zone.this](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/domain_zone) | resource |
| [ovh_me.account](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/me) | data source |
| [ovh_order_cart.cart](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/order_cart) | data source |
| [ovh_order_cart_product_plan.zone](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/order_cart_product_plan) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_create_zone"></a> [create\_zone](#input\_create\_zone) | false (default): the zone must already exist in the OVHcloud account. It is imported into the<br/>state and nothing is ordered. true: the zone is created through the OVHcloud order workflow,<br/>which needs a default payment method and permissions to place orders. | `bool` | `false` | no |
| <a name="input_ovh_subsidiary"></a> [ovh\_subsidiary](#input\_ovh\_subsidiary) | OVHcloud subsidiary used to order the zone. Only used when create\_zone is true; defaults to the subsidiary of the authenticated account. | `string` | `null` | no |
| <a name="input_zone_name"></a> [zone\_name](#input\_zone\_name) | Name of the DNS zone, for example example.com. | `string` | n/a | yes |
| <a name="input_zone_template"></a> [zone\_template](#input\_zone\_template) | Template of the zone when it is created: stub (only NS records), basic, minimized or redirect. Ignored when the zone is imported. Changing it later is ignored by this module; it would replace the zone. | `string` | `"stub"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_dnssec_supported"></a> [dnssec\_supported](#output\_dnssec\_supported) | Whether DNSSEC is supported by the zone. |
| <a name="output_imported"></a> [imported](#output\_imported) | true when the zone was adopted from an existing one, false when this module ordered it. |
| <a name="output_name_servers"></a> [name\_servers](#output\_name\_servers) | Name servers that host the DNS zone. |
| <a name="output_zone_name"></a> [zone\_name](#output\_zone\_name) | Name of the DNS zone. |
| <a name="output_zone_urn"></a> [zone\_urn](#output\_zone\_urn) | IAM URN of the DNS zone, to be used as the resource of an IAM policy. |

## Lifecycle and Safety Notes

- The `import` block is skipped when `create_zone = true` and is a no-op once the zone is in the state, so it can stay in the configuration.
- With `create_zone = false` and a zone that does not exist, the plan fails at import time. The module never falls back to ordering a zone.
- `lifecycle.prevent_destroy` makes `destroy` fail for this resource. To release a zone, remove it from the state first (`tofu state rm`) and terminate it deliberately outside Terraform.
- `plan` and `ovh_subsidiary` are excluded from change detection. They only matter at order time, so editing `zone_template` or `ovh_subsidiary` on an existing zone has no effect. Changing the template of an ordered zone would replace it, which this module prevents.
- In import mode the required `plan` block is filled with literal placeholders. They are never compared with the real zone.
- Creating a zone opens an order cart while planning (`ovh_order_cart`), so a plan with `create_zone = true` already needs order permissions.
- Importing an existing zone has not been verified against every zone template. Always review the first plan and expect a single `import` and no other change.
- Provider constraints are declared in `versions.tf`. The repository does not commit `.terraform.lock.hcl`. The module does not configure the `ovh` provider; credentials come from the caller or the provider's normal environment configuration.

## Examples

The examples are `terraform.tfvars.json` files, because this module is a root and cannot be called from another module. Run them from the module directory with `-var-file`. The format matches the `terraform.tfvars.json` that Firestartr writes from a claim's `values`:

- [Import an existing zone](https://github.com/prefapp/tfm/tree/main/modules/ovh-dns-zone/_examples/import-existing)
- [Order a new zone](https://github.com/prefapp/tfm/tree/main/modules/ovh-dns-zone/_examples/create)

## Resources

- **OVH Terraform Provider**: [`ovh_domain_zone`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/domain_zone)
- **OVH Terraform Provider**: [Consumer key access rules for resources that place orders](https://registry.terraform.io/providers/ovh/ovh/latest/docs/guides/order_consumer_key_access_rules)

## Support

For questions about this module, use the repository issue tracker or the owning infrastructure team.
<!-- END_TF_DOCS -->