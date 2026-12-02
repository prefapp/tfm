terraform {
  # The import block with for_each requires OpenTofu/Terraform >= 1.7.
  required_version = ">= 1.7.0"

  required_providers {
    ovh = {
      source  = "ovh/ovh"
      version = ">= 2.20.0, < 3.0.0"
    }
  }
}
