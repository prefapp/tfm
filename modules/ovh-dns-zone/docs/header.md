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
