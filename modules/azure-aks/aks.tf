# AKS section
module "aks" {
  # https://registry.terraform.io/modules/Azure/avm-res-containerservice-managedcluster/azurerm/latest
  source = "github.com/Azure/terraform-azurerm-avm-res-containerservice-managedcluster?ref=v0.8.3"

  # Pin a stable API version: the module's default (2026-03-01) rejects the
  # "upgradeStrategy" field it still sends for the default agent pool, causing
  # a 400 UnmarshalError on create/update.
  resource_types = {
    containerservice_managed_clusters = "Microsoft.ContainerService/managedClusters@${var.aks_api_version}"
  }

  location = var.location

  enable_rbac = true

  default_agent_pool = local.default_agent_pool

  api_server_access_profile = local.api_server_access_profile

  node_resource_group = var.node_resource_group

  auto_scaler_profile = local.auto_scaler_profile

  storage_profile = var.storage_profile

  support_plan = var.support_plan

  addon_profile_key_vault_secrets_provider = var.key_vault_secrets_provider_enabled ? {
    enabled = true

    config = {
      enable_secret_rotation = var.secret_rotation_enabled
      rotation_poll_interval = var.secret_rotation_interval
    }
  } : null

  kubernetes_version = var.aks_kubernetes_version

  auto_upgrade_profile = {
    node_os_upgrade_channel = var.auto_upgrade_profile.node_os_upgrade_channel
    upgrade_channel         = var.auto_upgrade_profile.upgrade_channel
  }

  agent_pools = local.agent_pools

  oidc_issuer_profile = {
    enabled = var.oidc_issuer_enabled
  }

  security_profile = {
    workload_identity = {
      enabled = var.workload_identity_enabled
    }
  }

  # Cluster (control plane) identity. Default: system-assigned (previous behaviour).
  # API Server VNet Integration with a custom VNet requires a user-assigned identity.
  managed_identities = var.cluster_user_assigned_identity_id == null ? {
    system_assigned            = true
    user_assigned_resource_ids = []
    } : {
    system_assigned            = false
    user_assigned_resource_ids = [var.cluster_user_assigned_identity_id]
  }

  name       = "${var.aks_prefix}-aks"
  dns_prefix = var.aks_prefix

  aad_profile = {
    managed           = true
    enable_azure_rbac = true
    tenant_id         = data.azurerm_client_config.current.tenant_id
  }

  network_profile = {
    network_plugin    = var.aks_network_plugin
    network_policy    = var.aks_network_policy
    network_dataplane = var.aks_network_dataplane

    load_balancer_sku = var.load_balancer_sku

    outbound_type = var.net_profile_outbound_type

    load_balancer_profile = (
      var.net_profile_outbound_type == "loadBalancer" &&
      var.load_balancer_profile_enabled
      ) ? {
        backend_pool_type       = var.load_balancer_backend_pool_type
        idle_timeout_in_minutes = var.load_balancer_idle_timeout_in_minutes
        outbound_ips = {
          public_ips = length(data.azurerm_public_ip.aks_public_ip) > 0 ? [
            {
              id = data.azurerm_public_ip.aks_public_ip[0].id
            }
          ] : null
        }
      } : null
    }

  upgrade_settings = var.aks_upgrade_settings == null ? null : {
    override_settings = var.aks_upgrade_settings.override_settings == null ? null : {
      force_upgrade = var.aks_upgrade_settings.override_settings.force_upgrade
      until         = var.aks_upgrade_settings.override_settings.until
    }
  }


  parent_id = data.azurerm_resource_group.this.id

  sku = {
    tier = var.aks_sku_tier
    name = var.aks_sku_name
  }

  tags = local.tags
}
