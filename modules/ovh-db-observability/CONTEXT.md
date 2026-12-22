# ovh-db-observability

**Not a Terraform module.** This directory ships importable monitoring assets (Grafana dashboards, alert rules and a metric allowlist) for OVHcloud managed MySQL and PostgreSQL. It contains no `.tf` files and creates no resources.

Terms below are specific to this directory. Cross-cutting vocabulary (Firestartr, ghaps,
`config`, CR, module contract, state boundary, composite module) lives in the root
[`CONTEXT.md`](../../CONTEXT.md); [`CONTEXT-MAP.md`](../../CONTEXT-MAP.md) lists the
other contexts.

## Language

**reference directory**:
A `modules/` entry that ships documentation or assets but no Terraform; consuming it as a module source fails.
_Avoid_: module

**OVH Prometheus endpoint**:
The HTTPS endpoint OVHcloud exposes per managed database service (enabled with `prometheus.enabled` in the `ovh-mysql` and `ovh-postgresql` modules). It serves Telegraf-collected metrics for the host and the engine.
_Avoid_: exporter

**metric allowlist**:
The `prometheus.relabel` rule in `alloy/` that keeps only the series used by the dashboards and alert rules, dropping the rest of the endpoint's output before remote write.

**dashboard**:
A Grafana JSON dashboard in `dashboards/`, with `datasource`, `job` and `service` template variables.

**alert rule file**:
A Prometheus-format rule group file in `alerts/`, importable as Grafana-managed rules or loadable into a Mimir/Prometheus ruler.

**scrape job**:
The `job` label (`ovh-mysql` or `ovh-postgresql`) that dashboards and rules select on; the Alloy scrape must set it.
