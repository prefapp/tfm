variable "project_id" {
  description = "Optional Public Cloud project ID or service_name; takes precedence over project_name."
  type        = string
  default     = null
}

variable "project_name" {
  description = "Optional Public Cloud project name; matched against OVHcloud project_name and description."
  type        = string
  default     = null
}

variable "cluster_name" {
  description = "Name of the Managed Kubernetes cluster."
  type        = string
}

variable "cluster_plan" {
  description = "MKS cluster plan, such as free or standard."
  type        = string
}

variable "update_policy" {
  description = "Managed Kubernetes cluster update policy."
  type        = string
  default     = "MINIMAL_DOWNTIME"

  validation {
    condition = contains([
      "ALWAYS_UPDATE",
      "MINIMAL_DOWNTIME",
      "NEVER_UPDATE",
    ], var.update_policy)
    error_message = "update_policy must be ALWAYS_UPDATE, MINIMAL_DOWNTIME, or NEVER_UPDATE."
  }
}

variable "region" {
  description = "OVHcloud region for the cluster."
  type        = string
}

variable "network_name" {
  description = "Exact name of the existing private network to attach to the cluster."
  type        = string
}

variable "subnet_cidr" {
  description = "CIDR of the existing subnet Kubernetes will use, for example 10.20.0.0/16."
  type        = string
}

variable "disable_public_networking" {
  description = "Disable public exposure of nodes and workloads. Only supported for Standard clusters and must be set at cluster creation."
  type        = bool
  default     = false
}

variable "use_user_gateway" {
  description = "Route node traffic through the gateway announced by the nodes subnet. Requires disable_public_networking = true and a Standard cluster."
  type        = bool
  default     = false
}

variable "attach_floating_ips" {
  description = "Attach OVHcloud Floating IPs to nodes in each node pool. When null, the setting is left unmanaged; true enables it and false explicitly disables it. Unsupported when disable_public_networking = true. Changing it recreates the nodes of every pool."
  type        = bool
  default     = null
}

variable "node_flavor" {
  description = "Default worker node flavor for node pools that do not set their own node_flavor. Changing the effective flavor of a pool recreates that pool."
  type        = string
}

variable "node_pools" {
  description = "Cluster node pools with non-negative integer capacities where min_nodes <= max_nodes and, when desired_nodes is set, min_nodes <= desired_nodes <= max_nodes; an empty availability_zones list leaves zone placement unspecified. Optional anti_affinity overrides the module-level anti_affinity for that pool; changing the effective value recreates the pool, and OVHcloud limits anti-affinity pools to 5 nodes. Optional node_flavor overrides the module-level node_flavor for that pool; changing the effective flavor recreates the pool. Optional template metadata and taints customize the Kubernetes nodes created in each pool."
  type = map(object({
    desired_nodes      = optional(number)
    min_nodes          = number
    max_nodes          = number
    availability_zones = list(string)
    anti_affinity      = optional(bool)
    node_flavor        = optional(string)
    labels             = optional(map(string), {})
    annotations        = optional(map(string), {})
    taints = optional(list(object({
      key    = string
      value  = optional(string, "")
      effect = string
    })), [])
    unschedulable = optional(bool, false)
  }))

  validation {
    condition = alltrue([
      for pool in values(var.node_pools) : try(
        pool.min_nodes >= 0 &&
        floor(pool.min_nodes) == pool.min_nodes &&
        pool.max_nodes >= 0 &&
        floor(pool.max_nodes) == pool.max_nodes &&
        pool.min_nodes <= pool.max_nodes &&
        (pool.desired_nodes == null ? true : (
          pool.desired_nodes >= 0 &&
          floor(pool.desired_nodes) == pool.desired_nodes &&
          pool.min_nodes <= pool.desired_nodes &&
          pool.desired_nodes <= pool.max_nodes
        )),
        false
      )
    ])
    error_message = "Each node pool must have non-negative integer capacities and, when desired_nodes is set, satisfy min_nodes <= desired_nodes <= max_nodes."
  }

  validation {
    condition = alltrue([
      for pool in values(var.node_pools) : length(pool.availability_zones) <= 1
    ])
    error_message = "Each node pool may specify at most one availability zone."
  }

  validation {
    condition = alltrue(flatten([
      for pool in values(var.node_pools) : [
        for taint in pool.taints : contains(["NoSchedule", "PreferNoSchedule", "NoExecute"], taint.effect)
      ]
    ]))
    error_message = "Each node pool taint effect must be NoSchedule, PreferNoSchedule, or NoExecute."
  }
}

variable "autoscale" {
  description = "Enable autoscaling for each node pool."
  type        = bool
}

variable "anti_affinity" {
  description = "Default anti-affinity for node pools that do not set their own anti_affinity. Changing the effective value of a pool recreates that pool."
  type        = bool
}

variable "cluster_version" {
  description = "Managed Kubernetes cluster version."
  type        = string
  nullable    = false
}
