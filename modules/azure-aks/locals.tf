locals {
  # Handle tags based on whether to use resource group tags or module-defined tags
  tags = var.tags_from_rg ? merge(data.azurerm_resource_group.this.tags, var.tags) : var.tags
}

locals {
  # api_server_access_profile: null keeps the previous behaviour (no profile sent).
  api_server_access_profile = (var.api_server_authorized_ip_ranges == null && var.api_server_vnet_integration == null) ? null : {
    authorized_ip_ranges               = var.api_server_authorized_ip_ranges
    enable_vnet_integration            = var.api_server_vnet_integration == null ? null : true
    subnet_id                          = try(var.api_server_vnet_integration.subnet_id, null)
    enable_private_cluster             = try(var.api_server_vnet_integration.private_cluster_enabled, null)
    enable_private_cluster_public_fqdn = try(var.api_server_vnet_integration.private_cluster_public_fqdn_enabled, null)
    private_dns_zone                   = try(lower(var.api_server_vnet_integration.private_dns_zone), null)
  }
}
