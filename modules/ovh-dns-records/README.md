<!-- BEGIN_TF_DOCS -->
# **OVHcloud DNS Records Terraform Module**

## Overview

This module manages the **records** of an existing OVHcloud DNS zone. Nothing else:

- It reads the zone with a data source. If the credentials that run the module cannot access the zone, the plan fails before anything is changed.
- It never orders, imports, adopts or destroys the zone, and it creates no service accounts, IAM policies or secrets. Those are account-level resources, managed by the account administrator.

Access is granted outside this module: the credentials of the caller must already be allowed to read the zone and to create, change and delete its records (`dnsZone:apiovh:get`, `dnsZone:apiovh:record/get`, `dnsZone:apiovh:record/create`, `dnsZone:apiovh:record/edit`, `dnsZone:apiovh:record/delete` and `dnsZone:apiovh:refresh`).

## Prerequisites

- The zone must already exist, and the credentials that run the module must have access to it.
  Both are granted by the account administrator, not by this module.
- In Firestartr, Prefapp is the OVHcloud partner: zones and access are granted with
  `firestartr-customer-ovh-dns`. Ask for the zone to be added to your customer before using this module.
- Records only resolve if the domain is delegated to the zone `name_servers`.

## Key Features

- **Fails closed**: a zone the caller cannot access stops the plan.
- **Declarative records**: a `records` map describes the records the module owns. Removing an entry deletes the record.
- **Child module**: it has no `import` block, so it can be called with a `module` block or used as a root.

## Basic Usage

```hcl
module "dns" {
  source = "git::https://github.com/prefapp/tfm.git//modules/ovh-dns-records?ref=ovh-dns-records-v0.1.0"

  zone_name = "example.com"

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
}
```

## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.10.0 |
| <a name="requirement_ovh"></a> [ovh](#requirement\_ovh) | >= 2.20.0, < 3.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_ovh"></a> [ovh](#provider\_ovh) | 2.26.0 |
| <a name="provider_terraform"></a> [terraform](#provider\_terraform) | n/a |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [ovh_domain_zone_record.this](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/domain_zone_record) | resource |
| [terraform_data.update_guard](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |
| [ovh_domain_zone.this](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/domain_zone) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_records"></a> [records](#input\_records) | DNS records of the zone managed by this module, indexed by a name of your choice that identifies<br/>each record in the state. Adding an entry creates the record, changing it updates the record and<br/>removing it deletes the record. subdomain is the record name relative to the zone ("www", or an<br/>empty string for the apex), never the full name: "www.example.com" or a name ending in a dot would<br/>create "www.example.com.example.com". ttl defaults to the zone TTL and must be at least 60 when set. | <pre>map(object({<br/>    subdomain = string<br/>    fieldtype = string<br/>    target    = string<br/>    ttl       = optional(number)<br/>  }))</pre> | `{}` | no |
| <a name="input_zone_name"></a> [zone\_name](#input\_zone\_name) | Name of an existing DNS zone, for example example.com. The credentials used to run the module must have access to it. | `string` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_dnssec_supported"></a> [dnssec\_supported](#output\_dnssec\_supported) | Whether DNSSEC is supported by the zone. |
| <a name="output_name_servers"></a> [name\_servers](#output\_name\_servers) | Name servers that host the DNS zone. |
| <a name="output_records"></a> [records](#output\_records) | Records managed by this module, indexed by the keys of the records variable. |
| <a name="output_zone_name"></a> [zone\_name](#output\_zone\_name) | Name of the DNS zone. |
| <a name="output_zone_urn"></a> [zone\_urn](#output\_zone\_urn) | IAM URN of the DNS zone. |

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
<!-- END_TF_DOCS -->