variable "project_description" {
  description = "Description of the OVHcloud Public Cloud project containing the MKS cluster, for example prefapp."
  type        = string

  validation {
    condition     = trimspace(var.project_description) != ""
    error_message = "project_description is required and must not be empty."
  }
}

variable "kube_id" {
  description = "OVHcloud Managed Kubernetes Service cluster ID."
  type        = string

  validation {
    condition     = trimspace(var.kube_id) != ""
    error_message = "kube_id is required and must not be empty."
  }
}

variable "cluster_name" {
  description = "Cluster name used in certificate requests and kubeconfigs."
  type        = string
  nullable    = false

  validation {
    condition     = length(var.cluster_name) <= 40 && can(regex("^[a-z0-9]([-a-z0-9]*[a-z0-9])?$", var.cluster_name))
    error_message = "cluster_name must be a DNS name of up to 40 characters using lowercase letters, numbers, and hyphens."
  }
}

variable "identities" {
  description = <<-EOT
    Access identity map. Keys are the certificate CN and ServiceAccount name.
    auth_methods accepts certificate, token, or both. Each enabled method must have
    a secret_paths.<method> entry when publish_to_okms is enabled.
    role accepts readonly (ClusterRole view), readwrite (ClusterRole edit), or cluster-admin (ClusterRole cluster-admin).
    scope accepts cluster (all namespaces) or namespaces (an explicit list).
    certificate_rotation_days (optional, certificate method only) is NOT an automatic renewal: nothing happens on
    its own. The certificate is only renewed when Terraform applies after that many days have passed since it
    was issued; without an apply the certificate simply expires. It must be shorter than expiration_seconds so the previous certificate overlaps the
    new one. Token credentials are never rotated by time; use credential_generation to rotate them.
  EOT
  type = map(object({
    role                      = string
    scope                     = string
    auth_methods              = optional(set(string), ["certificate"])
    namespaces                = optional(set(string), [])
    service_account_namespace = optional(string, "kube-system")
    secret_paths              = optional(map(string), {})
    expiration_seconds        = optional(number, 7776000)
    credential_generation     = optional(number, 0)
    certificate_rotation_days = optional(number, null)
  }))

  nullable = false

  default = {}

  validation {
    condition = alltrue([
      for name, identity in var.identities :
      length(name) <= 63 &&
      can(regex("^[a-z0-9]([-a-z0-9]*[a-z0-9])?$", name)) &&
      contains(["readonly", "readwrite", "cluster-admin"], identity.role) &&
      contains(["cluster", "namespaces"], identity.scope) &&
      (identity.scope == "cluster" ? length(identity.namespaces) == 0 : length(identity.namespaces) > 0) &&
      alltrue([
        for namespace in identity.namespaces :
        length(namespace) <= 63 &&
        can(regex("^[a-z0-9]([-a-z0-9]*[a-z0-9])?$", namespace))
      ]) &&
      length(identity.auth_methods) > 0 &&
      alltrue([for method in identity.auth_methods : contains(["certificate", "token"], method)]) &&
      (!contains(identity.auth_methods, "certificate") || (identity.expiration_seconds >= 600 && identity.expiration_seconds <= 31536000)) &&
      alltrue([for method, path in identity.secret_paths : contains(["certificate", "token"], method) && trimspace(path) != ""]) &&
      alltrue([for method in keys(identity.secret_paths) : contains(identity.auth_methods, method)]) &&
      identity.credential_generation >= 0 &&
      floor(identity.credential_generation) == identity.credential_generation &&
      length(identity.service_account_namespace) <= 63 &&
      can(regex("^[a-z0-9]([-a-z0-9]*[a-z0-9])?$", identity.service_account_namespace))
    ])
    error_message = "Each identity must have a valid DNS name, role readonly/readwrite/cluster-admin, valid scope and target namespace names, at least one certificate/token method, a valid ServiceAccount namespace, a non-negative integer generation, and non-empty paths for enabled methods. Certificate validity must be between 600 and 31536000 seconds (up to one year on OVH MKS)."
  }

  validation {
    condition = alltrue([
      for name, identity in var.identities :
      identity.certificate_rotation_days == null ? true : (
        contains(identity.auth_methods, "certificate") &&
        identity.certificate_rotation_days >= 1 &&
        floor(identity.certificate_rotation_days) == identity.certificate_rotation_days &&
        identity.certificate_rotation_days * 86400 < identity.expiration_seconds &&
        identity.certificate_rotation_days * 86400 < 31536000
      )
    ])
    error_message = "certificate_rotation_days must be a positive integer, requires the certificate method, and must be shorter than the certificate validity (expiration_seconds, at most 31536000 seconds = 365 days) so the previous certificate is still valid when the new one is issued."
  }
}

variable "okms_id" {
  description = "OVHcloud Secret Manager (OKMS) service ID where kubeconfigs will be published."
  type        = string

  validation {
    condition     = trimspace(var.okms_id) != ""
    error_message = "okms_id is required and must not be empty."
  }
}

variable "publish_to_okms" {
  description = "Publish each enabled kubeconfig as a new JSON version at the OKMS path specified for its identity and method."
  type        = bool
  default     = true
}

variable "export_local_kubeconfigs" {
  description = "Write enabled kubeconfigs locally with 0600 permissions, in addition to publishing them to OKMS when applicable."
  type        = bool
  default     = false
}
