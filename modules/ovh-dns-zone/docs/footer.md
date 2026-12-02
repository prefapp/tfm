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
