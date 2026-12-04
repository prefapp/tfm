## Lifecycle and Security Notes

- The module only manages the records declared in `records`. Records created by anything else, such as `external-dns`, are not touched. The records created by this module must not collide with the ones another tool writes: `external-dns` must not manage names that are in `records`.
- Moving a record to or from the apex (`subdomain = ""`) recreates the record (new record ID and a short gap), because the provider leaves an empty subdomain out of the update and would otherwise report success without changing anything. Any other change, such as renaming it between non-empty subdomains, changing its target or its `ttl`, or removing the `ttl` to use the zone default, is an in-place update.
- A record has a single owner. Every project of a customer may be able to write in the same zones, so if two claims declare the same record, each apply overwrites the other.
- Adding an entry to `records` creates the record, changing it updates the record and removing it deletes the record. A record that already exists is not adopted: creating it again fails or duplicates it, so import it first (see below).

## Importing an existing record

Import a record into the entry of `records` that will manage it, before the first apply. The import ID is `<record_id>.<zone_name>`, and the address is `ovh_domain_zone_record.this["<key>"]`, where `<key>` is the key of the entry in `records`:

```bash
terraform import 'module.dns.ovh_domain_zone_record.this["www"]' '123456.example.com'
```

- Get the record ID from the OVHcloud API: `GET /domain/zone/{zoneName}/record` lists the IDs, and `GET /domain/zone/{zoneName}/record/{id}` shows the `subdomain`, `fieldType` and `target` of each one.
- The `module.dns.` prefix is the name of the `module` block that calls this module. Omit it when the module is used as a root module.
- After the import, `subdomain`, `fieldtype`, `target` and `ttl` of the entry must match the existing record, or the next plan will change it.
- The module does not configure the `ovh` provider; credentials come from the caller or the provider's normal environment configuration.
- Provider constraints are declared in `versions.tf`. The repository does not commit `.terraform.lock.hcl`.

## Examples

- [Records](https://github.com/prefapp/tfm/tree/main/modules/ovh-dns-records/_examples/records) — two records in an existing zone.

## Resources

- **OVH Terraform Provider**: [`ovh_domain_zone`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/domain_zone)
- **OVH Terraform Provider**: [`ovh_domain_zone_record`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/domain_zone_record)

## Support

For issues, questions, or contributions related to this module, please visit the [repository's issue tracker](https://github.com/prefapp/tfm/issues).
