# ovh-postgresql

Owns one OVHcloud Public Cloud Databases for PostgreSQL cluster, its databases, PostgreSQL users, the OVH-managed `avnadmin` account, PgBouncer connection pools, and their connection credentials in an existing OKMS. The selected private network and subnet are existing infrastructure.

Terms below are specific to this module. Cross-cutting vocabulary (Firestartr, ghaps,
`config`, CR, module contract, state boundary, composite module) lives in the root
[`CONTEXT.md`](../../CONTEXT.md); [`CONTEXT-MAP.md`](../../CONTEXT-MAP.md) lists the
other contexts.

## Language

**managed cluster**:
An OVHcloud-managed PostgreSQL service, configured in one region and attached to one project.

**network region**:
The OpenStack region identifier of the existing private network and subnet; OVHcloud may label it differently from the Managed Database service region.

**connection pool**:
A managed PgBouncer endpoint for one declared database, with a selected pooling mode and optional user restriction.

**required extension**:
An extension name listed in OVHcloud's catalogue. Being listed does not imply availability across all PostgreSQL versions, plans or regions; the module checks only explicit documented version constraints and does not execute `CREATE EXTENSION`.

**direct connection secret**:
An OKMS JSON secret containing the direct endpoint, database, username and generated password for one declared user.

**avnadmin account**:
OVHcloud's built-in administrator of the managed cluster. It can log in, create databases and roles and replicate, but is not a superuser. Declaring the name `avnadmin` maps this existing account instead of creating a user, and the provider resets its password. It is reserved: `users` cannot declare it, and applications must not use it.

**administrator credential secret**:
An OKMS JSON secret containing only the `avnadmin` username and its generated password, like `ovh-mysql`.

**pool connection secret**:
An OKMS JSON secret containing the pool connection URI. The URI is sensitive and is never exposed as a module output.

**Prometheus endpoint**:
OVHcloud's optional per-node metrics endpoint for the managed cluster, scraped over HTTPS with basic authentication and subject to the cluster's IP restrictions.

**Prometheus credential secret**:
An OKMS JSON secret, present only while the Prometheus endpoint is enabled, containing the scrape `url`, all node `urls`, `username` and `password`. It is not covered by destroy guards, like `ovh-mysql`.

**maintained offer catalogue**:
A module-owned snapshot of stable PostgreSQL private-network offers, used during plan to validate version and region allowlists plus plan-specific flavor and disk limits; it does not establish that the selected dimensions are jointly available or currently offered to the caller's project.
