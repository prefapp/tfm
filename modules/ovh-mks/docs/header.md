> [!WARNING]
> **Avoid MKS-reserved private network CIDRs.** Do not use these ranges in the private network attached to your cluster:
>
> - **Free plan:** `10.2.0.0/16`, `10.3.0.0/16`, and `172.17.0.0/16`.
> - **Standard plan:** `10.240.0.0/13` and `10.3.0.0/16`.
>
> Standard plan pod and service ranges can be customized when creating or resetting a cluster. Changing them on a running cluster requires a reset and can cause data loss. See [OVHcloud MKS known limits](https://docs.ovhcloud.com/en/guides/public-cloud/containers-orchestration/managed-kubernetes/known-limits/).

# **OVHcloud Managed Kubernetes Service (MKS) Terraform Module**

## Overview

This module provisions an OVHcloud Managed Kubernetes Service (MKS) cluster and its node pools in an existing active Public Cloud project. It discovers the project from the supplied project selector, verifies that the project includes the requested cluster region, and discovers the private network and subnet within that region; the network and subnet are not created by this module.

Use it for a free control-plane cluster, a single-region cluster with one pool, or a standard multi-zone cluster with separate pools per availability zone. The cluster's Kubernetes version and update policy are configurable, and node pools support optional desired capacity, minimum/maximum capacity, autoscaling, anti-affinity, node flavor, availability-zone placement, Kubernetes node labels and annotations, taints, and the unschedulable setting.

## Key Features

- **Managed cluster**: Provisions an OVHcloud MKS cluster with a selected region, plan, Kubernetes version, and update policy.
- **Existing-network discovery**: Selects the private network by exact name and subnet by CIDR in the cluster region.
- **Private-only node networking**: Standard clusters can disable public exposure and optionally route node traffic through the gateway announced by the nodes subnet.
- **Flexible node pools**: Creates one or more named pools with independent capacity limits, flavor, and optional zone placement.
- **Autoscaling and placement**: Configures autoscaling for all pools, and anti-affinity with a module-level default that each pool can override.
- **Kubernetes node customization**: Optionally applies labels, annotations, taints, and the unschedulable setting to nodes in each pool.
- **Sensitive kubeconfig**: Exposes the cluster kubeconfig only as a sensitive Terraform output.

## Basic Usage

Use a released module tag in the Git source. Replace the example project, network, subnet, region, Kubernetes version, and flavor with values available in your OVHcloud account. `project_id` can be used instead of `project_name` and takes precedence when both are set.

### Standard multi-zone cluster

```hcl
module "ovh_mks" {
  source = "git::https://github.com/prefapp/tfm.git//modules/ovh-mks?ref=ovh-mks-vx.y.z"

  project_name    = "example-project"
  cluster_name    = "example-mks"
  cluster_plan    = "standard"
  region          = "EU-WEST-PAR"
  cluster_version = "<supported-version>"
  network_name    = "example-private-network"
  subnet_cidr     = "10.40.0.0/16"

  node_flavor   = "<available-flavor>"
  autoscale     = true
  anti_affinity = false
  node_pools = {
    zone-a = {
      min_nodes          = 1
      max_nodes          = 3
      availability_zones = ["eu-west-par-a"]
      anti_affinity      = true # overrides the module-level default for this pool
      labels             = { workload = "general" }
    }
    zone-b = {
      min_nodes          = 0
      max_nodes          = 3
      availability_zones = ["eu-west-par-b"]
      node_flavor        = "<other-available-flavor>" # overrides the module-level default for this pool
    }
    zone-c = {
      min_nodes          = 0
      max_nodes          = 3
      availability_zones = ["eu-west-par-c"]
    }
  }
}
```

The module-level `anti_affinity` is the default for every pool; set `anti_affinity` inside a pool to override it for that pool only. OVHcloud places the nodes of an anti-affinity pool on distinct hypervisors and limits such a pool to 5 nodes, so `max_nodes` must not exceed 5. Anti-affinity is immutable in OVHcloud: changing the effective value of a pool, either in the pool or through the module-level default it inherits, destroys and recreates that pool and its nodes.

The module-level `node_flavor` is likewise the default for every pool; set `node_flavor` inside a pool to override it for that pool only, for example to give one pool more memory or CPU than the rest. The flavor is immutable in OVHcloud: changing the effective flavor of a pool, either in the pool or through the module-level default it inherits, destroys and recreates that pool and its nodes.

To reserve a pool for selected workloads, configure a taint and optionally a node label on that pool. Workloads must tolerate the taint; use a node selector or node affinity for the label when they must run only on that pool. Taints alone do not attract workloads or provide exclusive node placement.

### Free control plane without worker nodes

```hcl
module "ovh_mks_free" {
  source = "git::https://github.com/prefapp/tfm.git//modules/ovh-mks?ref=ovh-mks-vx.y.z"

  project_name    = "example-project"
  cluster_name    = "example-mks-free"
  cluster_plan    = "free"
  region          = "GRA11"
  cluster_version = "<supported-version>"
  network_name    = "example-gra-private-network"
  subnet_cidr     = "10.41.0.0/16"

  node_flavor   = "<available-flavor>"
  autoscale     = false
  anti_affinity = false
  node_pools = {
    empty = {
      min_nodes          = 0
      max_nodes          = 0
      availability_zones = []
    }
  }
}
```

The free plan applies to the managed control plane. This example requests no worker nodes; creating or scaling worker nodes, and using other billable Public Cloud resources, may incur charges. See [`_examples/`](https://github.com/prefapp/tfm/tree/main/modules/ovh-mks/_examples) for complete examples, including a single pool without a fixed availability zone.

The private network and subnet must already exist in the selected Public Cloud project and region. They can be created separately with the [`ovh-network` module](https://github.com/prefapp/tfm/tree/main/modules/ovh-network).

For a Standard cluster, set `disable_public_networking = true` to prevent public exposure of nodes and workloads. To use the gateway announced by the nodes subnet, also set `use_user_gateway = true`; the module then also sets `private_network_routing_as_default = true` so nodes route through their private interface. The subnet must have a valid gateway configured and managed gateway requirements do not apply, but that gateway needs external connectivity (for example an `ovh_cloud_gateway` with `external_gateway.enabled = true`) or the nodes will have no internet access. These options require OVH provider version 2.26.0 or later, are not supported on the Free plan, and must be configured when creating the cluster. The Kubernetes API endpoint remains publicly reachable subject to its IP restrictions.

Set `attach_floating_ips = true` to attach Floating IPs to nodes in all node pools, or `false` to disable them explicitly; the default `null` leaves the setting unmanaged and omits the provider block. Changing this setting on existing pools recreates their worker nodes, which can disrupt workloads and lose node-local data, so drain and plan accordingly. OVHcloud supports node Floating IPs only for compatible Standard clusters and rejects them when `disable_public_networking = true`; the module validates enabling them in that case before apply and omits the block entirely. Floating IPs may incur charges and are available only in supported regions.

For a Standard cluster deployed across multiple availability zones, OVHcloud requires a Public Cloud gateway attached to the private network. This module does not create or manage the gateway, so provision and attach it before creating the cluster (for example, with `ovh-network`). The module discovers the network and subnet but does not validate that a gateway is attached.

The `kubeconfig` output contains credentials and is marked sensitive. Protect Terraform state and plan files, and do not commit or distribute the kubeconfig as plain text.
