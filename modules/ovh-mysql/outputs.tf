output "service_name" {
  description = "OVHcloud Public Cloud service name resolved for the selected project."
  value       = local.service_name
}

output "mysql_id" {
  description = "ID of the managed MySQL service."
  value       = ovh_cloud_project_database.mysql.id
}

output "mysql_description" {
  description = "Description assigned to the managed MySQL service."
  value       = ovh_cloud_project_database.mysql.description
}

output "mysql_status" {
  description = "Current service status reported by OVHcloud."
  value       = ovh_cloud_project_database.mysql.status
}

output "admin_username" {
  description = "OVHcloud MySQL administrator username."
  value       = ovh_cloud_project_database_user.admin.name
}

output "admin_secret_path" {
  description = "OKMS path storing the JSON MySQL administrator credentials."
  value       = ovh_okms_secret.admin.path
}

output "prometheus_enabled" {
  description = "Whether the OVHcloud Prometheus endpoint is enabled for the MySQL service."
  value       = var.prometheus.enabled
}

output "prometheus_targets" {
  description = "Prometheus scrape targets (host and port, one per node, sorted by URL), or an empty list when monitoring is disabled. Credentials are only stored in OKMS."
  value       = local.prometheus_targets
}

output "prometheus_secret_path" {
  description = "OKMS path storing the JSON Prometheus scrape credentials, or null when monitoring is disabled."
  value       = try(ovh_okms_secret.prometheus[0].path, null)
}

output "mysql_host" {
  description = "MySQL endpoint hostname for TLS connections."
  value       = try(one(local.mysql_endpoints).domain, null)
}

output "mysql_port" {
  description = "MySQL endpoint port."
  value       = try(one(local.mysql_endpoints).port, null)
}

output "mysql_ca" {
  description = "Service CA certificate required for TLS connections."
  value       = data.ovh_cloud_project_database_certificates.ca.ca
}

output "database_names" {
  description = "Names of MySQL databases managed by this module."
  value       = { for name, database in ovh_cloud_project_database_database.databases : name => database.name }
}

output "node_count" {
  description = "Number of nodes created for the selected MySQL plan."
  value       = length(local.node_ranges)
}

output "private_network_id" {
  description = "Regional OpenStack ID of the attached private network, or null when private networking is disabled."
  value       = var.use_private_network ? try(one(local.network_openstack_ids), null) : null
}

output "subnet_id" {
  description = "ID of the attached private subnet, or null when private networking is disabled."
  value       = var.use_private_network ? try(one(local.selected_subnets).id, null) : null
}
