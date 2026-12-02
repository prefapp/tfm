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
