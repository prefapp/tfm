resource "ovh_cloud_project_kube" "production" {
  service_name              = local.service_name
  name                      = var.cluster_name
  region                    = var.region
  plan                      = var.cluster_plan
  version                   = var.cluster_version
  update_policy             = var.update_policy
  disable_public_networking = var.disable_public_networking ? true : (lower(var.cluster_plan) == "standard" ? false : null)
  private_network_id        = try(one(local.network_openstack_ids), "")
  nodes_subnet_id           = try(one(local.selected_subnets).id, "")

  dynamic "private_network_configuration" {
    for_each = var.use_user_gateway ? [true] : []
    content {
      use_user_gateway                   = true
      private_network_routing_as_default = true
      default_vrack_gateway              = ""
    }
  }

  lifecycle {
    precondition {
      condition     = var.project_name != null || var.project_id != null
      error_message = "Set project_id or project_name to select the Public Cloud project."
    }

    precondition {
      condition     = local.service_name != null
      error_message = "Could not find exactly one active OVHcloud project. Check project_id or project_name; if both are set, project_id takes precedence."
    }

    precondition {
      condition     = length(try([for region in data.ovh_cloud_project_regions.regions[0].names : region if region == var.region], [])) == 1
      error_message = "The selected OVHcloud project does not have the requested region. Check region and project_id or project_name."
    }

    precondition {
      condition     = length(local.selected_networks) == 1
      error_message = "Could not find exactly one private network named by network_name in the selected Public Cloud project. Check that the ovh-network module has been applied."
    }

    precondition {
      condition     = length(local.network_openstack_ids) == 1
      error_message = "The private network does not have exactly one openstack_id for the cluster region. Check that the network is deployed in that region."
    }

    precondition {
      condition     = length(local.selected_subnets) == 1
      error_message = "Could not find exactly one subnet matching subnet_cidr in the selected network and region. Check the CIDR and that the ovh-network module has been applied."
    }

    precondition {
      condition     = !var.disable_public_networking || lower(var.cluster_plan) == "standard"
      error_message = "disable_public_networking is supported only for Standard MKS clusters."
    }

    precondition {
      condition     = !var.use_user_gateway || (var.disable_public_networking && lower(var.cluster_plan) == "standard")
      error_message = "use_user_gateway requires a Standard cluster with disable_public_networking = true."
    }

    precondition {
      condition     = !coalesce(var.attach_floating_ips, false) || !var.disable_public_networking
      error_message = "attach_floating_ips cannot be enabled when disable_public_networking = true; OVHcloud does not support Floating IPs on nodes of private-only clusters."
    }
  }
}

resource "ovh_cloud_project_kube_nodepool" "production" {
  for_each = var.node_pools

  service_name       = local.service_name
  kube_id            = ovh_cloud_project_kube.production.id
  name               = "${var.cluster_name}-${each.key}"
  flavor_name        = coalesce(each.value.node_flavor, var.node_flavor)
  desired_nodes      = each.value.desired_nodes == null ? null : each.value.desired_nodes
  min_nodes          = each.value.min_nodes
  max_nodes          = each.value.max_nodes
  autoscale          = var.autoscale
  anti_affinity      = coalesce(each.value.anti_affinity, var.anti_affinity)
  availability_zones = length(each.value.availability_zones) > 0 ? each.value.availability_zones : null

  dynamic "template" {
    for_each = length(each.value.labels) > 0 || length(each.value.annotations) > 0 || length(each.value.taints) > 0 || each.value.unschedulable ? [each.value] : []

    content {
      metadata {
        annotations = template.value.annotations
        finalizers  = []
        labels      = template.value.labels
      }

      spec {
        unschedulable = template.value.unschedulable
        taints        = template.value.taints
      }
    }
  }

  dynamic "attach_floating_ips" {
    for_each = var.attach_floating_ips != null && !var.disable_public_networking ? [var.attach_floating_ips] : []
    content {
      enabled = attach_floating_ips.value
    }
  }

  lifecycle {
    precondition {
      condition     = can(regex("^[a-z0-9-]+$", "${var.cluster_name}-${each.key}"))
      error_message = "The node pool name '${var.cluster_name}-${each.key}' may contain only lowercase letters, numbers, and hyphens (-), as required by OVHcloud."
    }

    precondition {
      condition     = !coalesce(each.value.anti_affinity, var.anti_affinity) || each.value.max_nodes <= 5
      error_message = "The node pool '${each.key}' uses anti-affinity, so max_nodes must be 5 or less, as required by OVHcloud."
    }
  }
}
