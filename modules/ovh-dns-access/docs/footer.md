## Lifecycle and Security Notes

- The client secret is stored in the Terraform state, and the OKMS secret contains the same value. Use an encrypted backend with tightly restricted access.
- With OVH provider 2.21.0, `ovh_okms_secret` has no import support. The `secret_path` must be new and unused, and it is immutable after creation. Destroying the Terraform resource deletes the secret.
- `additional_identity_urns` only adds identities to the policy. They keep their own credentials, which this module never reads or publishes: the secret holds the credentials of the service account created here.
- Names must be unique in the OVHcloud account, which can be shared. The defaults include the zone name for that reason.
- Removing the policy takes the access away immediately. Removing the service account invalidates its credentials.
- Provider constraints are declared in `versions.tf`. The repository does not commit `.terraform.lock.hcl`. The module does not configure the `ovh` provider; credentials come from the caller or the provider's normal environment configuration.

## Examples

- [Basic](https://github.com/prefapp/tfm/tree/main/modules/ovh-dns-access/_examples/basic) — every default.
- [Additional identity](https://github.com/prefapp/tfm/tree/main/modules/ovh-dns-access/_examples/additional-identity) — explicit names and an existing service account.

## Resources

- **OVH Terraform Provider**: [`ovh_me_api_oauth2_client`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/me_api_oauth2_client)
- **OVH Terraform Provider**: [`ovh_iam_policy`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/iam_policy)
- **OVH Terraform Provider**: [`ovh_okms_secret`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/okms_secret)
- **OVH Terraform Provider**: [`ovh_domain_zone` data source](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/domain_zone)

## Support

For questions about this module, use the repository issue tracker or the owning infrastructure team.
