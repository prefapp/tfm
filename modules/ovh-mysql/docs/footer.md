## Import and Lifecycle

The module manages these Terraform resources (addresses assume the caller names the module `ovh_mysql`):

- MySQL service: `module.ovh_mysql.ovh_cloud_project_database.mysql`
- Databases: `module.ovh_mysql.ovh_cloud_project_database_database.databases["<database-name>"]`
- OVH-managed administrator: `module.ovh_mysql.ovh_cloud_project_database_user.admin`
- OKMS administrator secret: `module.ovh_mysql.ovh_okms_secret.admin`
- Prometheus endpoint, when enabled: `module.ovh_mysql.ovh_cloud_project_database_prometheus.prometheus[0]`
- OKMS Prometheus secret, when enabled: `module.ovh_mysql.ovh_okms_secret.prometheus[0]`

Import an existing MySQL service with `<service_name>/mysql/<cluster_id>`:

```sh
terraform import 'module.ovh_mysql.ovh_cloud_project_database.mysql' '<service_name>/mysql/<cluster_id>'
```

Import each database with `<service_name>/mysql/<cluster_id>/<database_id>`:

```sh
terraform import 'module.ovh_mysql.ovh_cloud_project_database_database.databases["<database-name>"]' '<service_name>/mysql/<cluster_id>/<database_id>'
```

Import the OVH-managed administrator user with `<service_name>/mysql/<cluster_id>/<user_id>`:

```sh
terraform import 'module.ovh_mysql.ovh_cloud_project_database_user.admin' '<service_name>/mysql/<cluster_id>/<user_id>'
```

Import an already enabled Prometheus endpoint with `<service_name>/mysql/<cluster_id>`; the next apply replaces it (disables and re-enables the endpoint) to obtain a fresh password, because the provider only learns the password from a reset:

```sh
terraform import 'module.ovh_mysql.ovh_cloud_project_database_prometheus.prometheus[0]' '<service_name>/mysql/<cluster_id>'
```

The OVH provider does not document import for `ovh_okms_secret`; create the managed secret through this module or manage/import it outside this module before adoption.

Destroying the module deletes all managed databases and the MySQL service, including any data and backups retained by OVHcloud. It does not delete the Public Cloud project, private network, subnet or gateway. With `deletion_protection = true`, the module's `terraform_data` destroy guards run `local-exec` and fail before Terraform deletes each guarded database, service, or administrator secret. This behavior has been confirmed in a Firestartr TFWorkspace running OpenTofu: the runner executed all three guards and each returned a non-zero exit status. OVHcloud's native deletion protection also rejects service deletion. To permit deletion, set `deletion_protection = false` and apply that change first; then run destroy. The destroy provisioners require a POSIX-compatible shell on the Terraform runner. A failed provisioner blocks its dependent resource, but Terraform may still delete independent resources in parallel, so this is not an all-or-nothing transaction. Keep the module configuration and guard resources present until destroy is complete.

Changing the MySQL service `region` forces replacement and can destroy all database data. `network_region` is used only to discover the private network's regional OpenStack ID and subnet; it defaults to `region` but can differ when OVH uses distinct identifiers such as MySQL `GRA` and network `GRA11`. Changing the network attachment triggers a service rebuild and clears IP restrictions while the network changes; review connectivity and restore the intended allow-list after the update. Flavor and plan changes are applied in place as node template changes. OVHcloud only allows upgrading the node template: a change that it considers a downgrade is rejected when applying, and the only way to reach that configuration is to recreate the service. Each flavor belongs to a plan (for example `db1-4` is offered with `essential` and `b3-4` with `discovery`), so check the project's database availability before changing either. OVHcloud validates flavor availability and flavor-specific `disk_size` limits against its service availability when applying.

OVHcloud currently documents automatic daily backup retention of 2 days for `essential` and `discovery`, 14 days for `production`, and 30 days for `advanced`. MySQL backups use point-in-time recovery (PITR), with recovery points within the selected plan's retention period; OVHcloud currently documents continuous backups and an RPO of a few minutes. The plan also determines the service SLA; consult the current [MySQL capabilities and limitations](https://docs.ovhcloud.com/en/guides/public-cloud/databases/mysql-capabilities/) and [automated backups guide](https://docs.ovhcloud.com/en/guides/public-cloud/databases/backups/) before choosing a plan.

Automated plan-mode tests use Terraform provider mocking. The module requires Terraform 1.9 or later because its input validation checks relationships between variables.

The module maps `avnadmin` to OVHcloud's pre-existing administrator and resets its password during initial management. Removing the Terraform user resource does not delete that account or revoke its password. Removing `ovh_okms_secret.admin` deletes the credential secret from OKMS; retain or migrate the secret before destroying the module if consumers still need the credentials. The module's destroy guard protects the secret using the same `deletion_protection` setting as the MySQL service.

The default `admin_password_reset = "initial"` ensures the existing administrator's password is reset when the resource is first managed. Changing `admin_password_reset` later requests another reset and publishes a new OKMS secret version. The password is not exported as a Terraform output. However, the OVH user resource password and OKMS `version.data` are stored in Terraform state; encrypt the state and restrict access to state and plan files. OKMS retains prior versions according to its secret metadata.

The Prometheus endpoint resets its password when it is created. Changing `prometheus.password_reset` replaces the endpoint (it is disabled and re-enabled, briefly interrupting scrapes) because provider v2.25.0 would otherwise plan the OKMS secret with the previous password; the new password is then published as a new OKMS secret version. Scrape targets are read after the service is updated, so scaling the plan publishes the new node URLs in the same apply; any pending service change may also publish a new, possibly identical, OKMS version. Setting `prometheus.enabled = false` disables the endpoint in OVHcloud and deletes its OKMS secret; it never affects database data. The Prometheus secret is deliberately not covered by `deletion_protection` because its credentials can be regenerated at any time. Like the administrator password, the Prometheus password is stored in Terraform state.

The administrator is for operations and must not be used as an application identity. OVHcloud API-created users receive administrator-equivalent privileges; least-privilege application users require SQL management outside this module.

MySQL's OVHcloud connection URI uses TLS, but the server also accepts unencrypted connections. Require TLS in every client; use the exposed project CA for server verification, and configure SQL-managed application accounts to require SSL where appropriate. The CA is shared by Public Cloud Databases services in the project.

The module requires at least one effective IP restriction. An empty `ip_restrictions` list is rejected because OVH provider v2.25.0 omits empty restrictions from update requests, leaving previously configured CIDRs in place. When private networking is disabled, configure explicit allowed CIDRs.

## Examples

- [Discovery with private network](https://github.com/prefapp/tfm/tree/main/modules/ovh-mysql/_examples/discovery-private-network) — one-node MySQL service, private subnet access and one logical database.
- [Production HA](https://github.com/prefapp/tfm/tree/main/modules/ovh-mysql/_examples/production-ha) — two-node service, advanced settings, backups in two regions and Prometheus monitoring.

## Resources

- **OVHcloud MySQL capabilities**: [Plans, versions, flavors, storage and supported regions](https://docs.ovhcloud.com/en/guides/public-cloud/databases/mysql-capabilities.md); [project database availability API](https://docs.ovhcloud.com/en/guides/public-cloud/databases/getting-started.md)
- **OVHcloud MySQL connections and users**: [Network access and user privileges](https://docs.ovhcloud.com/en/guides/public-cloud/databases/mysql-prepare-for-incoming-connections/)
- **OVHcloud deletion protection**: [Managed database deletion protection](https://docs.ovhcloud.com/en/guides/public-cloud/databases/databases-deletion-protection/)
- **OVHcloud Terraform provider**: [`ovh_cloud_project_database`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_project_database), [`ovh_cloud_project_database_database`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_project_database_database), [`ovh_cloud_project_database_prometheus`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/cloud_project_database_prometheus), [`ovh_cloud_project_database_capabilities`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/cloud_project_database_capabilities), and [`ovh_cloud_project_database_certificates`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/cloud_project_database_certificates)
- **OVHcloud private network module**: [`ovh-network`](https://github.com/prefapp/tfm/tree/main/modules/ovh-network)

## Support

For questions, issues, or contributions related to this module, visit the [repository issue tracker](https://github.com/prefapp/tfm/issues).
