/*
  This Terraform script is used to define the variables required for the
  configuration of an EKS cluster. It includes variables for basic cluster
  configuration like region, cluster version, and cluster name. It also includes
  variables for more complex configurations like node groups, security group
  ids, IAM roles, and various feature flags (like enable_irsa,
  create_cluster_iam_role, etc.). Additionally, it defines variables for AWS
  auth users and roles, various IAM resources, subnet ids, VPC id, fargate
  profiles, and cluster addons. Lastly, it includes variables for cluster
  encryption config, log group retention, and cluster tags.
*/

variable "region" {
  description = "AWS region where the EKS cluster will be deployed"
  type        = string
}

variable "cluster_version" {
  description = "Kubernetes version for the EKS cluster"
  type        = string
}

variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
}

variable "tags" {
  description = "A map of tags to add to all resources"
  type        = map(any)
}

variable "cluster_iam_role_arn" {
  description = "ARN of an existing IAM role to use for the EKS cluster. If not provided and create_cluster_iam_role is true, a new IAM role will be created."
  type        = string
  default     = null
}

variable "node_groups" {
  description = "Define dynamically the different k8s node groups"
  type        = any
  default     = {}
}

variable "create_cluster_iam_role" {
  description = "Create IAM role for cluster"
  type        = bool
  default     = true
}

variable "enable_irsa" {
  description = "Enable IRSA"

  type = bool

  default = true
}

# IAMs
variable "create_alb_ingress_iam" {
  description = "Create IAM resources for alb-ingress"
  type        = bool
  default     = false
}

variable "create_cloudwatch_iam" {
  description = "Create IAM resources for cloudwatch"
  type        = bool
  default     = false
}

variable "create_efs_driver_iam" {
  description = "Create IAM resources for efs-driver"
  type        = bool
  default     = false
}

variable "create_external_dns_iam" {
  description = "Create IAM resources for external-dns"
  type        = bool
  default     = false
}

variable "externaldns_tags" {
  description = "Tags to apply to the ExternalDNS IAM resources"
  type        = map(any)
  default     = {}
}

variable "external_dns_role_name" {
  description = "IAM role name for external-dns. Leave null to auto-generate using the cluster name. For backward compatibility, set to 'external-dns-Kubernetes'."
  type        = string
  default     = null
}

variable "create_parameter_store_iam" {
  description = "Create IAM resources for parameter-store"
  type        = bool
  default     = false
}

variable "alb_ingress_role_name" {
  description = "IAM role name for ALB Ingress. Leave null to auto-generate per cluster (format: k8s-<project>-<env>-oidc-role-<cluster_name>). For backward compatibility, use: k8s-<tags.project>-<tags.env>-oidc-role."
  type        = string
  default     = null
}

variable "parameter_store_role_name" {
  description = "IAM role name for Parameter Store. Leave null to auto-generate per cluster (format: iam_role_parameter_store_all-<cluster_name>). For backward compatibility, use: iam_role_parameter_store_all."
  type        = string
  default     = null
}

variable "subnet_ids" {
  description = "List of subnet IDs for the EKS cluster"
  type        = list(string)
  default     = null
}

variable "subnet_tags" {
  description = "Map of subnet tags to filter which subnets we want"
  type        = map(string)
  default     = null
}

variable "vpc_tags" {
  description = "Map of VPC tags to filter which VPC we want"
  type        = map(string)
  default     = null
}

variable "vpc_id" {
  description = "VPC ID for the EKS cluster"
  type        = string
  default     = null
}

variable "fargate_profiles" {
  description = "Define dynamically the different fargate profiles"
  type = list(object({
    name = string
    selectors = list(object({
      namespace = string
      labels    = map(string)
    }))
    tags = map(string)
  }))

  default = []

  validation {
    condition     = length(var.fargate_profiles) == length(distinct([for profile in var.fargate_profiles : profile.name]))
    error_message = "Each fargate profile name must be unique. Duplicate names are not allowed."
  }
}

variable "node_security_group_additional_rules" {
  description = "Additional rules to add to the node security group"
  type        = any
}

variable "cluster_security_group_additional_rules" {
  description = "Additional rules for the cluster security group"
  type        = any
  default     = {}
}

variable "cluster_endpoint_public_access" {
  description = "Indicates whether or not the Amazon EKS public API server endpoint is enabled. Default is false."
  type        = bool
  default     = false
}

variable "cluster_endpoint_public_access_cidrs" {
  description = "List of IPv4 CIDR blocks allowed to reach the public API server endpoint. Only used when cluster_endpoint_public_access is true. The module creates IPv4 clusters, and EKS rejects IPv6 blocks on them."
  type        = list(string)
  default     = ["0.0.0.0/0"]

  validation {
    condition = length(var.cluster_endpoint_public_access_cidrs) > 0 && alltrue([
      for c in var.cluster_endpoint_public_access_cidrs :
      can(cidrnetmask(c))
    ])
    error_message = "cluster_endpoint_public_access_cidrs must be a non-empty list of IPv4 CIDR blocks (for example \"203.0.113.10/32\")."
  }
}

variable "cluster_endpoint_private_access" {
  description = "Indicates whether or not the Amazon EKS private API server endpoint is enabled. Default is true."
  type        = bool
  default     = true
}

variable "cluster_addons" {
  description = "Addons to deploy to the cluster"
  type        = any
  default     = {}
}

variable "create_kms_key" {
  description = "Create KMS key for cluster"
  type        = bool
  default     = true
}

variable "cluster_encryption_config" {
  description = "Cluster encryption config"
  type        = any
  default     = null
}

variable "cluster_security_group_id" {
  description = "Existing cluster security group ID to use. If not provided, a new security group will be created."
  type        = string
  default     = ""
}

variable "cloudwatch_log_group_retention_in_days" {
  description = "Number of days to retain log events"
  type        = number
  default     = 14
}

variable "create_cluster_security_group" {
  description = "Create cluster security group"
  type        = bool
  default     = true
}

variable "cluster_tags" {
  description = "Tags to apply to the EKS cluster"
  type        = map(string)
  default     = {}
}

variable "access_entries" {
  description = "Access entries to apply to the EKS cluster"
  type        = any
  default     = {}
}

variable "enable_backstage_reader_access_entry" {
  description = "Create an EKS access entry and cluster-wide read-only access policy for the configured Backstage IAM role"
  type        = bool
  default     = false
}

variable "backstage_reader_role_name" {
  description = "IAM role name to discover for Backstage access. Defaults to the Firestartr integration role name."
  type        = string
  default     = "FirestartrBackstageReader"

  validation {
    condition     = trimspace(var.backstage_reader_role_name) != ""
    error_message = "backstage_reader_role_name must not be empty."
  }
}

variable "backstage_reader_role_tags" {
  description = "Tags that the Backstage IAM role must have to be granted EKS access. Defaults to the Firestartr integration tags."
  type        = map(string)
  default = {
    FirestartrIntegration = "backstage-reader"
    ManagedBy             = "Prefapp"
    ProvisionedBy         = "CloudFormation"
  }

  validation {
    condition     = length(var.backstage_reader_role_tags) > 0
    error_message = "backstage_reader_role_tags must contain at least one tag to verify the IAM role before granting access."
  }
}

variable "enable_argocd_admin_access_entry" {
  description = "Create an EKS access entry and cluster-admin access policy for the configured ArgoCD IAM role"
  type        = bool
  default     = false
}

variable "argocd_admin_role_name" {
  description = "IAM role name to discover for ArgoCD access. Defaults to the Firestartr integration role name."
  type        = string
  default     = "FirestartrArgoCDAdmin"

  validation {
    condition     = trimspace(var.argocd_admin_role_name) != ""
    error_message = "argocd_admin_role_name must not be empty."
  }
}

variable "argocd_admin_role_tags" {
  description = "Tags that the ArgoCD IAM role must have to be granted EKS access. Defaults to the Firestartr integration tags."
  type        = map(string)
  default = {
    FirestartrIntegration = "argocd-admin"
    ManagedBy             = "Prefapp"
    ProvisionedBy         = "CloudFormation"
  }

  validation {
    condition     = length(var.argocd_admin_role_tags) > 0
    error_message = "argocd_admin_role_tags must contain at least one tag to verify the IAM role before granting access."
  }
}

variable "enable_karpenter" {
  description = "Enable Karpenter provisioning"
  type        = bool
  default     = false
}

variable "karpenter_service_account_name" {
  description = "Set the name of K8s service account karpenter controller"
  type        = string
  default     = "karpenter-sa"
}

variable "karpenter_namespace_name" {
  description = "Set the name of K8s namespace where is deployed the karpenter controller"
  type        = string
  default     = "karpenter"
}

variable "karpenter_controller_enable_inline_policy" {
  description = "Determines whether the controller policy is created as a standard IAM policy or inline IAM policy. This can be enabled when the error `LimitExceeded: Cannot exceed quota for PolicySize: 6144` is received since standard IAM policies have a limit of 6,144 characters versus an inline role policy's limit of 10,240 ([Reference](https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_iam-quotas.html))"
  type        = bool
  default     = false
}

variable "karpenter_node_iam_role_additional_policies" {
  description = "Additional IAM policies to attach to the Karpenter node IAM role, as a map of name => policy ARN. No policy beyond the submodule defaults is attached unless listed here (e.g. AmazonSSMManagedInstanceCore for Session Manager). Only used when `enable_karpenter = true`."
  type        = map(string)
  default     = {}

  validation {
    condition = alltrue([
      for arn in values(var.karpenter_node_iam_role_additional_policies) : can(regex("^arn:[^:]+:iam::[^:]*:policy/.+$", arn))
    ])
    error_message = "Every value in karpenter_node_iam_role_additional_policies must be an IAM policy ARN (arn:<partition>:iam::<account|aws>:policy/<name>)."
  }
}

variable "create_cloudwatch_log_group" {
  description = "Create CloudWatch log group for the EKS cluster"
  type        = bool
  default     = true
}

variable "cloudwatch_log_group_class" {
  description = "The class of the CloudWatch log group to create, e.g., 'STANDARD' or 'INFREQUENT_ACCESS'."
  type        = string
  default     = null
}

variable "enabled_log_types" {
  description = "A list of the desired control plane logs to enable. For more information, see Amazon EKS Control Plane Logging documentation (https://docs.aws.amazon.com/eks/latest/userguide/control-plane-logs.html)"
  type        = list(string)
  default     = ["audit", "api", "authenticator"]
}

variable "create_auto_mode_iam_resources" {
  description = "Determines whether to create/attach IAM resources for EKS Auto Mode. Useful for when using only custom node pools and not built-in EKS Auto Mode node pools."
  type        = bool
  default     = true
}
