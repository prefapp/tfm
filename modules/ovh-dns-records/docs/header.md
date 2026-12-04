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
