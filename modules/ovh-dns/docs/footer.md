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
- **OVH Terraform Provider**: [`ovh_domain_zone_record`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/domain_zone_record)
- **OVH Terraform Provider**: [`ovh_me_api_oauth2_client`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/me_api_oauth2_client)
- **OVH Terraform Provider**: [`ovh_iam_policy`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/iam_policy)
- **OVH Terraform Provider**: [`ovh_okms_secret`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/okms_secret)

## Support

For questions about this module, use the repository issue tracker or the owning infrastructure team.
