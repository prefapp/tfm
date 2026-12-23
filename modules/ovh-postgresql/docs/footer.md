## Extensions

This module does not run SQL. Apply required extensions separately in each target database:

```sql
CREATE EXTENSION IF NOT EXISTS vector;
```

The provider has no managed PostgreSQL extension resource and OVHcloud's capabilities data source does not return extensions. The module therefore checks extension names against the [OVHcloud extension catalogue](https://docs.ovhcloud.com/en/guides/public-cloud/databases/postgresql-extensions.md) and enforces its explicit constraints for TimescaleDB and pgvectorscale. The catalogue lists TimescaleDB and says **"Not yet available on PG18"**. It does not publish a TimescaleDB compatibility matrix by plan or region, nor specify a TimescaleDB extension version or edition. OVHcloud's [general PostgreSQL capabilities](https://docs.ovhcloud.com/en/guides/public-cloud/databases/postgresql-capabilities.md) say the database service is available in all Public Cloud 1-AZ and 3-AZ regions and describe the Discovery, Essential, Production, Business, Advanced and Enterprise plans, but do not establish TimescaleDB availability for every plan/region combination. Accordingly, the module rejects TimescaleDB on PostgreSQL 18 only; passing that check is not confirmation that the extension is available for a particular offer. Confirm the intended combination with OVHcloud before deployment. The same catalogue documents pgvectorscale for PostgreSQL 16 and 17. For pgvector, the module catalogue label is `pgvector`, while its SQL extension name is `vector`. `CREATE EXTENSION` permissions and required activation order are the caller's responsibility.

## Secrets and External Secrets Operator

Each user secret is JSON with `host`, `port`, `username`, `password` and `database`. Each pool secret is JSON with `uri`. The module outputs only secret paths; configure External Secrets Operator to read the relevant OKMS paths and map JSON properties to Kubernetes Secret keys. Passwords and pool URIs remain in Terraform state despite not being outputs. OVH provider v2.25.0 does not mark the computed pool URI as sensitive, so Terraform plan output and saved plan files may contain it; provider debug logging can include the full pool response. Do not expose plan output, saved plan files or `TF_LOG=DEBUG` logs to broad audiences, and restrict access to Terraform state and CI logs. This provider limitation cannot be fixed by the module without changing the provider.

The common service outputs follow the `ovh-mysql` naming pattern: `service_name`, `postgresql_id`, `postgresql_description`, `postgresql_status`, `postgresql_host`, `postgresql_port`, `postgresql_ca`, and `database_names`. PostgreSQL-specific outputs include `postgresql_endpoints`, `database_ids`, `user_secret_paths`, `pool_secret_paths`, and non-sensitive `pool_endpoints`. No output contains a password or credential-bearing URI. `disk_size` is required for this module and is validated against the maintained plan/flavor catalogue.

The administrator secret holds only `username` (`avnadmin`) and `password`, the same shape as `ovh-mysql`, so it maps to a Kubernetes Secret identically for both modules; take the endpoint from the `postgresql_host` and `postgresql_port` outputs. It lives at `admin_secret_path` (default `postgresql/<name>/avnadmin`); the path is exposed as the `admin_secret_path` output and the account name as `admin_username`. The administrator secret's OKMS metadata carries `managed_by = "ovh-postgresql"` (as `ovh-mysql` does), `service`, `username` and `type = "postgresql-admin"`, merged with `secret_custom_metadata`. `avnadmin` is OVHcloud's default administrator: it can log in and has `CREATEDB`, `CREATEROLE` and `REPLICATION`, but it is not a superuser. It suits administrative SQL such as changing database ownership, granting privileges and revoking `CONNECT`, and must not be used by applications. `users` cannot declare the name `avnadmin`. The default `admin_password_reset = "initial"` resets the password when the account is first managed; change it to rotate the password and publish a new OKMS version. Each reset closes the existing connections of `avnadmin` only. Adopting this on a cluster created by an earlier module version resets the password of its existing `avnadmin` account on the next apply.

### Prometheus monitoring

Set `prometheus = { enabled = true }` to turn on OVHcloud's Prometheus endpoint; it is disabled by default. The module then writes a JSON secret to `prometheus.secret_path` (default `postgresql/<name>/monitoring/prometheus`, the same pattern as `ovh-mysql`) with `url` (first node URL, `https://<host>:<port>/metrics`), `urls` (every node URL, comma-separated), `username` and `password`, and metadata `type = "postgresql-prometheus"` merged with `secret_custom_metadata`. `urls` and the `prometheus_targets` output are sorted by URL, and `url` is the first of them, so a different API response order changes nothing. Scrape every URL with HTTPS and basic authentication. The endpoint certificate is signed by the Public Cloud project CA, exposed as the `postgresql_ca` output; give it to the scraper to verify TLS; the endpoint follows the cluster's IP restrictions and private-network attachment, so the scraper must reach the database network. The `prometheus_targets` and `prometheus_secret_path` outputs expose the targets and the secret path, never the password. The password is reset when the endpoint is created. Changing `prometheus.password_reset` replaces the endpoint (it is disabled and re-enabled, briefly interrupting scrapes) because provider v2.25.0 would otherwise plan the OKMS secret with the previous password; the new password is then published as a new OKMS version. Scrape targets are read after the cluster is updated, so scaling the plan publishes the new node URLs in the same apply; any pending cluster change may also publish a new, possibly identical, OKMS version. Setting `enabled = false` disables the endpoint and deletes its secret without affecting data; the Prometheus secret is deliberately outside the destroy guards because its credentials can be regenerated at any time.

Default secret paths follow the `ovh-mysql` pattern `<engine>/<name>/<account>`: `postgresql/<name>/avnadmin` for the administrator, `postgresql/<name>/<user name>` for each user, `postgresql/<name>/pools/<pool name>` for each pool and `postgresql/<name>/monitoring/prometheus` for Prometheus. `secret_path` on a user or pool, `admin_secret_path` and `prometheus.secret_path` override them. Every resulting path must be unique.

**Upgrading from 0.2.0.** Earlier versions defaulted user and pool secrets to `<name>/<user name>` and `<name>/pools/<pool name>`. Without an explicit `secret_path`, the new default moves them and Terraform replaces the secrets; the destroy guards block that replacement while `deletion_protection = true`. To keep the previous paths, set `secret_path` on each user and pool to them. To move to the new paths in a state with `deletion_protection = true`, use three separate applies, because the guards read the protection value stored in state and a change of path and `deletion_protection = false` in the same apply still fails: (1) upgrade the module with `secret_path` set to the previous paths and `deletion_protection = false`, so the guards store `false`; (2) remove those `secret_path` overrides, apply the move and repoint consumers such as External Secrets Operator to the new paths, since the old secrets are deleted from OKMS; (3) set `deletion_protection = true` again and apply.

New PostgreSQL users have no privileges on database objects by default. Manage required database/schema/table grants with SQL migrations; the OVHcloud API only manages the `replication` role.

## Maintained Offer Catalogue

`data/postgresql-offers.json` contains a maintained snapshot derived from stable PostgreSQL private-network offers captured from one Public Cloud project on the recorded date. The module uses it as separate allowlists for engine versions and regions, plus plan-specific flavor and disk minimum, maximum and increment values. It does not record or validate whether a particular version, plan, region and flavor combination is offered together, nor whether an offer is currently available to the caller's project. The module consumer is responsible for choosing a valid combination; OVHcloud remains authoritative and may reject it during apply. Refresh the snapshot from a new availability query and review the diff when offers change.

The `db1-*` flavors (plans `essential`, `business` and `enterprise`) were offered in only 7 of the 12 catalogued regions (`BHS`, `DE`, `GRA`, `SBG`, `SGP`, `UK`, `WAW`) when the snapshot was taken, while the `b3-*` flavors were offered in all 12; the catalogue does not validate this, so check the region before choosing a `db1-*` flavor. Disk limits and node counts were identical across all regions and versions.

The catalogue represents private networking because the module always attaches to an existing private network and subnet. Database node count is derived from the selected plan. The network name and subnet CIDR are resolved from the caller's project and are not part of OVHcloud's offer catalogue.

## Backup, SLA and Pool Guidance

OVHcloud automatically backs up databases and supports point-in-time recovery within the plan's retention window. Current PostgreSQL plan documentation lists:

| Plan | Nodes | Backup retention |
|---|---:|---:|
| `discovery` | 1 | 2 days |
| `essential` | 1 | 2 days |
| `production` | 2 | 14 days |
| `business` | 2 | 14 days |
| `advanced` | 3 | 30 days |
| `enterprise` | 3 | 30 days |

SLA availability and current offer terms depend on the plan and region and can change. OVHcloud's public capabilities page does not specify a numeric SLA for each plan; confirm the applicable SLA in the service contract. Review the [PostgreSQL capabilities](https://docs.ovhcloud.com/en/guides/public-cloud/databases/postgresql-capabilities/) and [automated backup](https://docs.ovhcloud.com/en/guides/public-cloud/databases/backups/) documentation for the selected region and plan.

Use the direct endpoint for workloads relying on session affinity or features incompatible with PgBouncer transaction mode. Pools are useful when many application connections need multiplexing over fewer backend connections. OVHcloud's [pool guide](https://docs.ovhcloud.com/en/guides/public-cloud/databases/postgresql-pool/) describes mode-specific limitations.

## Import and Lifecycle

Resource addresses assume the caller names the module `postgresql`:

- Cluster: `module.postgresql.ovh_cloud_project_database.postgresql`, import ID `<service_name>/postgresql/<cluster_id>`.
- Database: `module.postgresql.ovh_cloud_project_database_database.database["<key>"]`, import ID `<service_name>/postgresql/<cluster_id>/<database_id>`.
- User: `module.postgresql.ovh_cloud_project_database_postgresql_user.user["<key>"]`, import ID `<service_name>/<cluster_id>/<user_id>`.
- Pool: `module.postgresql.ovh_cloud_project_database_postgresql_connection_pool.pool["<key>"]`, import ID `<service_name>/<cluster_id>/<pool_id>`.
- Administrator: `module.postgresql.ovh_cloud_project_database_postgresql_user.admin`, import ID `<service_name>/<cluster_id>/<user_id>` with the ID of `avnadmin`. Import is not required: declaring the name `avnadmin` maps the pre-existing account. Removing the resource from Terraform does not delete the account or revoke its password.
- Prometheus endpoint, when enabled: `module.postgresql.ovh_cloud_project_database_prometheus.prometheus[0]`. Do not import the Prometheus endpoint. To adopt an endpoint that is already enabled outside Terraform, set `prometheus.enabled = true`: creating the resource enables the endpoint and resets its password even if it was already enabled, so the module publishes a working password.
- OKMS secret: OVH provider v2.25.0 does not implement import for `ovh_okms_secret`; existing secrets at generated paths cannot be adopted with `terraform import`.

For example, with the module call named `postgresql`, import the cluster with:

```shell
terraform import 'module.postgresql.ovh_cloud_project_database.postgresql' '<service_name>/postgresql/<cluster_id>'
```

The provider's import formats are documented for [clusters](https://registry.terraform.io/providers/ovh/ovh/2.25.0/docs/resources/cloud_project_database), [databases](https://registry.terraform.io/providers/ovh/ovh/2.25.0/docs/resources/cloud_project_database_database), [PostgreSQL users](https://registry.terraform.io/providers/ovh/ovh/2.25.0/docs/resources/cloud_project_database_postgresql_user) and [connection pools](https://registry.terraform.io/providers/ovh/ovh/2.25.0/docs/resources/cloud_project_database_postgresql_connection_pool). The module uses provider v2.25.x; use each resource's corresponding address and ID format above. The ID components are the Public Cloud project service name, cluster ID, and child resource ID as applicable.

Destroying the module deletes the managed cluster and all data in it, its declared databases/users/pools, and the OKMS secrets (including the administrator secret) at the configured paths. It does not delete the Public Cloud project, private network, subnet or OKMS. OVHcloud deletion protection protects the cluster; Terraform destroy-time guards also protect each managed database, user, pool and OKMS secret, with a barrier preventing parallel child deletion during a full destroy. For an intentional destroy or removal of one of these resources, set `deletion_protection = false` and apply before destroying or changing the configuration. Keep the module configuration present during destroy so Terraform can run its guards. The module warns (a Terraform `check`, not an error) when `deletion_protection = false` is used on any plan other than `discovery` and `essential`: both are single-node plans with 2 days of backup retention, intended for non-critical environments, while the multi-node plans are expected to keep protection on. Disabling protection on `essential` therefore removes the cluster, its children and its OKMS secrets without that warning, so do it deliberately. Use backups and verify retention first. The local lifecycle harness `bash scripts/test_deletion_guards.sh` verifies protected full destroy, child removal/replacement and the allowed destroy path. Changing network/subnet triggers a service rebuild and may temporarily interrupt connectivity. Changing the region recreates the cluster. Changing a database or user key changes its Terraform address and can cause replacement unless state is migrated. Plan validates catalogue membership and plan-specific flavor/disk limits, not cross-dimension offer compatibility or live availability; OVHcloud remains authoritative during apply.

Changing a pool's optional user restriction recreates that pool because OVHcloud provider v2.25.0 models `user_id` as Optional+Computed and omits empty IDs from update requests. This also causes existing pools to be recreated once when adopting this lifecycle rule; schedule the rollout for the possible connection interruption.

Changing `password_reset` or replacing a user restricted to a pool also recreates that pool so its connection URI and OKMS secret are refreshed with the current credentials. This interrupts pool connections during the apply. Provider v2.25.0 still cannot revoke the `replication` role by updating `roles` to an empty list because its update payload omits empty roles. To revoke it without dropping the user or affecting its grants and owned objects, set `roles = []` and run `ALTER ROLE "user_name" NOREPLICATION;` through an approved database-administration procedure; the provider cannot perform this transition itself.

## Examples

- [discovery-private-network](https://github.com/prefapp/tfm/tree/main/modules/ovh-postgresql/_examples/discovery-private-network) — one private node, one database and one user.
- [production-pooling](https://github.com/prefapp/tfm/tree/main/modules/ovh-postgresql/_examples/production-pooling) — two nodes, a transaction-mode connection pool and Prometheus monitoring.

## Resources

- **OVHcloud PostgreSQL capabilities**: [Versions, plans, networking, roles, backups and retention](https://docs.ovhcloud.com/en/guides/public-cloud/databases/postgresql-capabilities/)
- **OVHcloud PostgreSQL extensions**: [Supported extension catalogue](https://docs.ovhcloud.com/en/guides/public-cloud/databases/postgresql-extensions/)
- **OVHcloud PostgreSQL pools**: [Modes and client limitations](https://docs.ovhcloud.com/en/guides/public-cloud/databases/postgresql-pool/)
- **OVHcloud API authentication**: [Classic API signatures](https://docs.ovhcloud.com/en/guides/manage-and-operate/api/first-steps/) and [service-account OAuth2](https://docs.ovhcloud.com/en/guides/account-and-service-management/account-information/authenticate-api-with-service-account/)
- **OVHcloud Public Cloud pricing**: [Database flavor and storage offers](https://www.ovhcloud.com/en-gb/public-cloud/prices/#postgresql)
- **OVHcloud Terraform provider v2.25.0**: [`ovh_cloud_project_database`](https://registry.terraform.io/providers/ovh/ovh/2.25.0/docs/resources/cloud_project_database), [`ovh_cloud_project_database_database`](https://registry.terraform.io/providers/ovh/ovh/2.25.0/docs/resources/cloud_project_database_database), [`ovh_cloud_project_database_postgresql_user`](https://registry.terraform.io/providers/ovh/ovh/2.25.0/docs/resources/cloud_project_database_postgresql_user), [`ovh_cloud_project_database_postgresql_connection_pool`](https://registry.terraform.io/providers/ovh/ovh/2.25.0/docs/resources/cloud_project_database_postgresql_connection_pool), [`ovh_cloud_project_database_prometheus`](https://registry.terraform.io/providers/ovh/ovh/2.25.0/docs/resources/cloud_project_database_prometheus), [`ovh_okms_secret`](https://registry.terraform.io/providers/ovh/ovh/2.25.0/docs/resources/okms_secret)

The module uses OVH provider v2.25.x, which fixes the built-in `avnadmin` user adoption panic introduced in v2.23.0.

## Support

For questions, issues or contributions related to this module, visit the [repository issue tracker](https://github.com/prefapp/tfm/issues).
