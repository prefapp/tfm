# **OVHcloud Managed MySQL Terraform Module**

## Overview

This module provisions an OVHcloud Public Cloud Databases for MySQL service, its logical databases, and the service's OVH-managed `avnadmin` account in an existing Public Cloud project. The generated administrator credentials are stored in an OVHcloud Key Management Service (OKMS) secret. It selects the project by `project_id` or `project_name`, checks the requested MySQL version and flavor against live project capabilities, and derives the number of nodes from the selected plan.

By default, every node attaches to an existing private network and subnet discovered by exact network name and subnet CIDR. The MySQL service region and private-network region are separate inputs: for example, OVH may use `GRA` for managed databases and `GRA11` for the network's regional OpenStack identifiers. The module also restricts incoming connections to that subnet unless explicit CIDR restrictions are supplied. Flavor availability and disk capacity are finally validated by OVHcloud when creating the service.

## Key Features

- **Managed MySQL service**: Creates MySQL with a selected version, plan, flavor, disk size and advanced configuration.
- **Plan-derived topology**: Creates one node for `essential` or `discovery`, two for `production`, or three for `advanced`.
- **Existing private network**: Discovers and attaches the regional network ID and subnet ID without managing the network itself.
- **Private-by-default access**: Defaults the MySQL IP allow-list to the selected subnet; public-wide CIDRs require explicit opt-in. Empty allow-lists are rejected to avoid preserving stale access rules.
- **Logical databases**: Creates a set of named databases in the managed service.
- **Administrator credential storage**: Resets the existing OVH-managed `avnadmin` password and publishes username/password JSON to OKMS.
- **Optional Prometheus monitoring**: Enables OVHcloud's Prometheus endpoint on demand and publishes the scrape URL(s), username and password to OKMS.
- **Destroy guards**: Uses `terraform_data` and runner-side `local-exec` to block deletion of the service, managed databases and administrator secret while `deletion_protection` is enabled.

## Basic Usage

Configure the `ovh` provider in the caller. The private network and subnet must exist before applying this module.

### Single-node MySQL with private networking

```hcl
module "ovh_mysql" {
  source = "git::https://github.com/prefapp/tfm.git//modules/ovh-mysql?ref=ovh-mysql-vx.y.z"

  project_name = "example-project"
  okms_id      = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
  name         = "example-mysql"
  region         = "GRA"
  network_region = "GRA11"
  engine_version = "8.4"
  plan           = "discovery"
  flavor         = "b3-4"

  network_name   = "example-private-network"
  subnet_cidr    = "10.40.0.0/16"
  databases      = ["application"]
}
```

### Production topology with additional backup region

```hcl
module "ovh_mysql_production" {
  source = "git::https://github.com/prefapp/tfm.git//modules/ovh-mysql?ref=ovh-mysql-vx.y.z"

  project_name = "example-project"
  okms_id      = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
  name         = "example-mysql-production"
  region         = "GRA"
  network_region = "GRA11"
  engine_version = "8.4"
  plan           = "production"
  flavor         = "b3-8"

  network_name   = "example-private-network"
  subnet_cidr    = "10.40.0.0/16"
  backup_regions = ["GRA", "SBG"]
  databases      = ["application", "audit"]

  advanced_configuration = {
    "mysql.sql_require_primary_key" = "true"
  }
}
```

The module manages only the OVH-provided `avnadmin` account; it does not create application users. `avnadmin` has administrator-equivalent privileges and must not be used by applications; create SQL-managed accounts with least privilege through a separate workflow. The `okms_id` input is required and `admin_secret_path` optionally overrides the default path `mysql/<name>/avnadmin`. The default `admin_password_reset = "initial"` resets the OVH-managed password when the account is first managed. Change that value to request later rotations and publish a new OKMS version. MySQL connections accept TLS and the module exposes the project's CA; configure clients to require TLS and verify the server identity. Both Terraform state and plan files can contain the password, so protect them with encryption and access controls.

### Prometheus monitoring

```hcl
module "ovh_mysql" {
  # ...
  prometheus = {
    enabled = true
  }
}
```

Monitoring is disabled by default. When enabled, the module turns on OVHcloud's Prometheus endpoint and writes a JSON secret to OKMS at `prometheus.secret_path` (default `mysql/<name>/monitoring/prometheus`) with `url` (first node URL, `https://<host>:<port>/metrics`), `urls` (every node URL, comma-separated), `username` and `password`. `urls` and the `prometheus_targets` output are sorted by URL, and `url` is the first of them, so a different API response order changes nothing. Scrape every URL with HTTPS and basic authentication. The endpoint certificate is signed by the Public Cloud project CA, exposed as the `mysql_ca` output; give it to the scraper to verify TLS; the endpoint follows the service's IP restrictions and private-network attachment, so the scraper must reach the database network. The `prometheus_targets` and `prometheus_secret_path` outputs expose the targets and the secret path; the password is only stored in OKMS and Terraform state.
