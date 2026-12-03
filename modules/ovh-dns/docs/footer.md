## Lifecycle and Security Notes

- The module only manages the records declared in `records`. Records created by anything else, such as `external-dns`, are not touched. The records created by this module must not collide with the ones another tool writes.
- Adding an entry to `records` creates the record, changing it updates the record and removing it deletes the record. A record that already exists is not adopted: creating it again fails or duplicates it, so import it first.
- The module does not configure the `ovh` provider; credentials come from the caller or the provider's normal environment configuration.
- Provider constraints are declared in `versions.tf`. The repository does not commit `.terraform.lock.hcl`.

## Examples

- [Records](https://github.com/prefapp/tfm/tree/main/modules/ovh-dns/_examples/records) — two records in an existing zone.

## Resources

- **OVH Terraform Provider**: [`ovh_domain_zone`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/domain_zone)
- **OVH Terraform Provider**: [`ovh_domain_zone_record`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/domain_zone_record)

## Support

For issues, questions, or contributions related to this module, please visit the [repository's issue tracker](https://github.com/prefapp/tfm/issues).
