# OVH managed databases observability

> [!WARNING]
> This directory **DOES NOT contain a Terraform module**. It ships importable monitoring assets for the databases created with [`ovh-mysql`](../ovh-mysql) and [`ovh-postgresql`](../ovh-postgresql).

## Provider

| | |
|---|---|
| **Provider** | OVHcloud (Public Cloud managed databases: MySQL and PostgreSQL) |
| **Metric source** | The OVH-managed Prometheus endpoint of each database service (`prometheus.enabled = true` in the modules above). Metrics are collected by Telegraf, so they are named `mysql_*`, `postgresql_*`, `cpu_*`, `mem_*`, `disk_*`... and are all exposed untyped; use `rate()`/`increase()` on counters. |
| **Visualisation / alerting** | Grafana (Cloud or self-hosted) with a Prometheus-compatible data source. The assets are client-agnostic. |

The same layout can host assets for other providers later (for example `aws-rds-observability`); this one only applies to OVHcloud.

## Contents

```
alloy/scrape-and-allowlist.alloy   metric allowlist (Grafana Alloy prometheus.relabel)
dashboards/ovh-mysql.json          MySQL health and capacity dashboard
dashboards/ovh-postgresql.json     PostgreSQL health and capacity dashboard
alerts/ovh-mysql.rules.yaml        24 alert rules, Prometheus rule format
alerts/ovh-postgresql.rules.yaml   22 alert rules, Prometheus rule format
```

## How to use it

1. **Scrape.** Collect the endpoint with your own Alloy/Prometheus scrape (HTTPS, basic auth with the `username`/`password` the modules publish to OKMS). Name the jobs `ovh-mysql` and `ovh-postgresql`: dashboards and rules select on `job`.
2. **Filter.** Put `alloy/scrape-and-allowlist.alloy` between the scrape and `remote_write`. On a real MySQL dump it drops 1,391 series to 133, and PostgreSQL from 380 to 131.
3. **Dashboards.** In Grafana: Dashboards > New > Import > upload the JSON, then choose the Prometheus data source. Variables: `datasource`, `job`, `service` (and `datname` for PostgreSQL).
4. **Alerts.** Grafana: Alerting > Alert rules > Import to Grafana-managed rules (or `mimirtool rules load alerts/*.yaml` for a Mimir ruler). Choose the data source and a target folder, then route by the labels `severity` (`info`, `warning`, `critical`), `provider` and `engine`.

## What is covered

- **Capacity and forecasting:** disk usage with linear projection (`predict_linear`), inodes, memory, swap, CPU, load per core, disk IO saturation.
- **MySQL:** uptime/restarts, connections and refused connections, slow queries, InnoDB buffer pool hit ratio and waits, row locks and deadlocks, history list length, redo log waits, temp tables spilling to disk, full scans and joins.
- **PostgreSQL:** transaction-ID wraparound progress, cache hit ratio, rollback ratio, deadlocks, temp file spill, checkpoint pressure, backend fsyncs, replication lag and stalled consumers, database size and growth.
- **Pipeline health:** `up == 0` for the scrape endpoint and connections dropped by the OVH service rate limit.

## Known limits

- OVH does **not** expose `max_connections`, so connection saturation cannot be alerted as a percentage. MySQL alerts on `Connection_errors_max_connections` (a connection was actually refused); for PostgreSQL, add an absolute threshold on `postgresql_pg_stat_activity_conn_count` that matches your plan.
- `postgresql_transactions_txns / postgresql_transactions_freeze_limit` is treated as progress towards the autovacuum freeze limit. Verify the meaning against your service before relying on the 50% / 75% thresholds.
- `postgresql_pg_stat_activity_oldest_conn_age` is the age of the oldest *connection*, not of the oldest transaction, so it is only a dashboard panel.
- MySQL replication lag is not exposed on the primary (the `mysql_slave_*` family is present but stale there), so no replication alert is provided.
- Per-table MySQL sizes (`mysql_table_schema_*`) are excluded: one series per table. Add them to the allowlist if you need per-schema growth.
- Thresholds are conservative defaults. Tune them to the plan size and workload.
- Alert rules use `for` durations and the `increase()` guards to avoid flapping on low traffic; low-traffic databases can still look noisy on ratio panels.

## Provenance

Metric names and labels come from real endpoint output of OVH MySQL and PostgreSQL services. The PromQL of every dashboard panel and alert rule is syntax-checked with `promtool`; the allowlist covers every metric the assets use.
