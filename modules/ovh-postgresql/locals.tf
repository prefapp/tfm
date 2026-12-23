locals {
  postgresql_catalog = jsondecode(file("${path.module}/data/postgresql-offers.json"))
  network_region     = coalesce(var.network_region, var.region)

  selected_projects = [
    for project in data.ovh_cloud_projects.projects.projects : project
    if var.project_id != null ? (
      project.project_id == var.project_id || project.service_name == var.project_id
      ) : (
      var.project_name != null ? (
        lower(project.project_name) == lower(var.project_name) || lower(project.description) == lower(var.project_name)
      ) : false
    )
  ]
  service_name = try(one(local.selected_projects).service_name, null)

  selected_networks = try([
    for network in data.ovh_cloud_project_network_privates.networks[0].networks : network
    if network.name == var.network_name
  ], [])
  network_openstack_ids = try([
    for network_region in one(local.selected_networks).regions : network_region.openstack_id
    if network_region.region == local.network_region
  ], [])
  selected_subnets = try([
    for subnet in data.ovh_cloud_project_network_private_subnets.subnets[0].subnets : subnet
    if subnet.cidr == var.subnet_cidr && contains([for pool in subnet.ip_pools : pool.region], local.network_region)
  ], [])

  selected_offer = try(local.postgresql_catalog.plans[var.plan].flavors[lower(var.flavor)], null)
  node_count     = try(local.postgresql_catalog.plans[var.plan].nodes, 0)
  valid_offer = try(
    contains(local.postgresql_catalog.versions, var.engine_version) &&
    contains(local.postgresql_catalog.regions, var.region) &&
    local.postgresql_catalog.network == "private" &&
    local.selected_offer != null &&
    var.disk_size >= local.selected_offer.disk_min &&
    var.disk_size <= local.selected_offer.disk_max &&
    (var.disk_size - local.selected_offer.disk_min) % local.selected_offer.disk_step == 0,
    false
  )

  ip_restrictions = length(var.ip_restrictions) > 0 ? var.ip_restrictions : [{
    ip          = var.subnet_cidr
    description = "Private database subnet"
  }]

  direct_endpoint = one([
    for endpoint in ovh_cloud_project_database.postgresql.endpoints : endpoint
    if endpoint.component == "postgresql"
  ])

  postgresql_endpoints = [
    for endpoint in ovh_cloud_project_database.postgresql.endpoints : {
      component = endpoint.component
      domain    = endpoint.domain
      port      = endpoint.port
      ssl       = endpoint.ssl
      ssl_mode  = endpoint.ssl_mode
    }
  ]

  admin_secret_path = coalesce(var.admin_secret_path, "postgresql/${var.name}/avnadmin")
  user_secret_paths = {
    for key, user in var.users : key => coalesce(user.secret_path, "postgresql/${var.name}/${user.name}")
  }
  pool_secret_paths = {
    for key, pool in var.connection_pools : key => coalesce(pool.secret_path, "postgresql/${var.name}/pools/${pool.name}")
  }
  prometheus_secret_path  = coalesce(var.prometheus.secret_path, "postgresql/${var.name}/monitoring/prometheus")
  prometheus_secret_paths = var.prometheus.enabled ? [local.prometheus_secret_path] : []

  # Sorted by URL so that a different API response order neither produces a diff
  # nor publishes a new OKMS version nor changes the node behind `url`.
  prometheus_targets_by_url = {
    for target in try(data.ovh_cloud_project_database_prometheus.prometheus[0].targets, []) :
    "https://${target.host}:${target.port}/metrics" => { host = target.host, port = target.port }
  }
  prometheus_urls    = sort(keys(local.prometheus_targets_by_url))
  prometheus_targets = [for url in local.prometheus_urls : local.prometheus_targets_by_url[url]]

  supported_extensions = toset([
    "address_standardizer", "address_standardizer_data_us", "aiven_extras",
    "bloom", "bool_plperl", "btree_gin", "btree_gist", "citext", "cube", "dblink",
    "dict_int", "earthdistance", "fuzzystrmatch", "h3", "h3_postgis", "hll", "hstore",
    "intagg", "intarray", "isn", "jsonb_plperl", "lo", "ltree", "pageinspect", "pgaudit", "pg_buffercache",
    "pg_cron", "pg_partman", "pg_prewarm", "pg_repack", "pg_similarity",
    "pg_stat_statements", "pg_trgm", "pgcrypto", "pgrowlocks", "pgstattuple",
    "pgvector", "pgvectorscale", "plperl", "plpgsql", "postgis", "postgis_legacy",
    "postgis_raster", "postgis_sfcgal", "postgis_tiger_geocoder", "postgis_topology",
    "postgres_fdw", "pgrouting", "rum", "seg", "sslinfo", "tablefunc", "tcn", "timescaledb",
    "tsm_system_rows", "tsm_system_time", "unit", "unaccent", "uuid-ossp"
  ])

  extension_version_constraints = {
    bool_plperl   = contains(["15", "16", "17", "18", "19"], var.engine_version)
    hll           = contains(["15", "16", "17", "18", "19"], var.engine_version)
    pg_similarity = contains(["15", "16", "17", "18", "19"], var.engine_version)
    pgvector      = contains(["15", "16", "17", "18", "19"], var.engine_version)
    pgvectorscale = contains(["16", "17"], var.engine_version)
    timescaledb   = var.engine_version != "18"
  }
}

data "ovh_cloud_projects" "projects" {}

data "ovh_cloud_project_network_privates" "networks" {
  count        = local.service_name == null ? 0 : 1
  service_name = local.service_name == null ? "" : local.service_name
}

data "ovh_cloud_project_network_private_subnets" "subnets" {
  count        = length(local.selected_networks) == 1 ? 1 : 0
  service_name = local.service_name == null ? "" : local.service_name
  network_id   = try(one(local.selected_networks).id, "")
}
