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

variable "okms_id" {
  description = "ID of the OVHcloud KMS (OKMS) where the MySQL administrator credentials are stored."
  type        = string

  validation {
    condition     = length(trimspace(var.okms_id)) > 0
    error_message = "okms_id must not be empty."
  }
}

variable "admin_secret_path" {
  description = "Optional OKMS path for the JSON document containing the MySQL administrator username and password. Defaults to mysql/<name>/avnadmin."
  type        = string
  default     = null

  validation {
    condition     = var.admin_secret_path == null ? true : length(trimspace(var.admin_secret_path)) > 0
    error_message = "admin_secret_path must not be empty when set."
  }
}

variable "admin_password_reset" {
  description = "Reset trigger for the OVHcloud avnadmin password. Defaults to an initial reset; change this value to rotate the password and publish a new OKMS secret version."
  type        = string
  default     = "initial"
}

variable "name" {
  description = "Description assigned to the managed MySQL service."
  type        = string

  validation {
    condition     = length(trimspace(var.name)) > 0
    error_message = "name must not be empty."
  }
}

variable "region" {
  description = "OVHcloud MySQL region where all service nodes are deployed."
  type        = string

  validation {
    condition     = length(trimspace(var.region)) > 0
    error_message = "region must not be empty."
  }
}

variable "network_region" {
  description = "Optional OVHcloud region identifier used to discover the private network and subnet. Defaults to region; set it when network IDs use a different regional identifier, such as GRA11 for a MySQL region GRA."
  type        = string
  default     = null

  validation {
    condition     = var.network_region == null ? true : length(trimspace(var.network_region)) > 0
    error_message = "network_region must not be empty when set."
  }
}

variable "engine_version" {
  description = "MySQL engine version; must be present in the selected project's live capabilities."
  type        = string

  validation {
    condition     = length(trimspace(var.engine_version)) > 0
    error_message = "engine_version must not be empty."
  }
}

variable "plan" {
  description = "MySQL plan: essential (1 node), discovery (1 node), production (2 nodes), or advanced (3 nodes)."
  type        = string

  validation {
    condition     = contains(["essential", "discovery", "production", "advanced"], var.plan)
    error_message = "plan must be essential, discovery, production, or advanced."
  }
}

variable "flavor" {
  description = "MySQL node flavor; must be present in the selected project's live capabilities."
  type        = string

  validation {
    condition     = length(trimspace(var.flavor)) > 0
    error_message = "flavor must not be empty."
  }
}

variable "disk_size" {
  description = "Optional database disk size in GB. OVHcloud validates its supported range for the selected MySQL flavor."
  type        = number
  default     = null

  validation {
    condition     = var.disk_size == null ? true : (var.disk_size >= 0 && floor(var.disk_size) == var.disk_size)
    error_message = "disk_size must be a non-negative integer when set. OVHcloud validates flavor-specific limits."
  }
}

variable "use_private_network" {
  description = "Attach every MySQL node to an existing private network and subnet. Set false explicitly for a service without private-network attachment."
  type        = bool
  default     = true
}

variable "network_name" {
  description = "Exact name of the existing private network. Required when use_private_network is true."
  type        = string
  default     = null
}

variable "subnet_cidr" {
  description = "CIDR of the existing subnet to attach and, by default, allow through the MySQL IP restriction list. Required when use_private_network is true."
  type        = string
  default     = null

  validation {
    condition     = var.subnet_cidr == null ? true : can(cidrhost(var.subnet_cidr, 0))
    error_message = "subnet_cidr must be a valid CIDR when set."
  }
}

variable "ip_restrictions" {
  description = "Non-empty list of allowed source CIDRs. null defaults to the private subnet CIDR; set explicit CIDRs when private networking is disabled. Empty lists are rejected because the OVH provider may omit them and preserve prior access rules."
  type = list(object({
    ip          = string
    description = optional(string, "")
  }))
  default = null

  validation {
    condition = var.ip_restrictions == null ? true : alltrue([
      for restriction in var.ip_restrictions : can(cidrhost(restriction.ip, 0))
    ])
    error_message = "Every ip_restrictions ip must be a valid CIDR."
  }

  validation {
    condition = var.ip_restrictions == null ? (var.use_private_network && var.subnet_cidr != null) : (
      length(var.ip_restrictions) > 0 && (var.allow_public_access || alltrue([
        for restriction in var.ip_restrictions : try(tonumber(split("/", restriction.ip)[1]) != 0, false)
      ]))
    )
    error_message = "ip_restrictions must be non-empty unless private networking supplies the default subnet CIDR; unrestricted IPv4 or IPv6 CIDRs (/0) require allow_public_access = true."
  }
}

variable "allow_public_access" {
  description = "Explicitly allow unrestricted IPv4 or IPv6 CIDRs with a /0 prefix in ip_restrictions. Avoid this outside temporary testing."
  type        = bool
  default     = false
}

variable "databases" {
  description = "List of MySQL database names to create in the service; names must be unique."
  type        = list(string)
  default     = []

  validation {
    condition = alltrue([
      for database in var.databases : length(trimspace(database)) > 0 && length(database) <= 64
    ])
    error_message = "Each database name must contain 1 to 64 non-whitespace characters."
  }

  validation {
    condition     = length(var.databases) == length(toset(var.databases))
    error_message = "Database names must be unique."
  }
}

variable "advanced_configuration" {
  description = "Optional MySQL advanced configuration settings supported by OVHcloud."
  type        = map(string)
  default     = {}
}

variable "backup_time" {
  description = "Optional daily backup start time in UTC, formatted as hh:mm:ss."
  type        = string
  default     = null

  validation {
    condition     = var.backup_time == null ? true : can(regex("^([01][0-9]|2[0-3]):[0-5][0-9]:[0-5][0-9]$", var.backup_time))
    error_message = "backup_time must use 24-hour UTC hh:mm:ss format."
  }
}

variable "maintenance_time" {
  description = "Optional daily maintenance start time in UTC, formatted as hh:mm:ss."
  type        = string
  default     = null

  validation {
    condition     = var.maintenance_time == null ? true : can(regex("^([01][0-9]|2[0-3]):[0-5][0-9]:[0-5][0-9]$", var.maintenance_time))
    error_message = "maintenance_time must use 24-hour UTC hh:mm:ss format."
  }
}

variable "backup_regions" {
  description = "Optional backup destination regions, with at most two regions and including the MySQL node region. OVHcloud validates availability of each backup region."
  type        = set(string)
  default     = null

  validation {
    condition     = var.backup_regions == null ? true : length(var.backup_regions) <= 2
    error_message = "backup_regions may contain at most two distinct regions."
  }
}

variable "prometheus" {
  description = "Optional OVHcloud Prometheus endpoint. When enabled, the scrape credentials are published as JSON (url, urls, username, password) to OKMS at secret_path, defaulting to mysql/<name>/monitoring/prometheus. Change password_reset to rotate the password."
  type = object({
    enabled        = optional(bool, false)
    password_reset = optional(string, "initial")
    secret_path    = optional(string)
  })
  default  = {}
  nullable = false

  validation {
    condition     = length(trimspace(var.prometheus.password_reset)) > 0
    error_message = "prometheus.password_reset must not be empty."
  }

  validation {
    condition     = var.prometheus.secret_path == null ? true : length(trimspace(var.prometheus.secret_path)) > 0
    error_message = "prometheus.secret_path must not be empty when set."
  }
}

variable "deletion_protection" {
  description = "Enable OVHcloud deletion protection and Terraform destroy guards for the service, databases, and administrator secret. Disable and apply it before destroying these resources."
  type        = bool
  default     = true
}
