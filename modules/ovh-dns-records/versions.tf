terraform {
  required_version = ">= 1.10.0"

  required_providers {
    ovh = {
      source  = "ovh/ovh"
      version = ">= 2.20.0, < 3.0.0"
    }
  }
}
