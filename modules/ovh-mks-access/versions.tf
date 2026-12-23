terraform {
  required_version = ">=1.5.0"
  required_providers {
    ovh = {
      source  = "ovh/ovh"
      version = ">= 2.20.0, < 3.0.0"
    }

    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.35"
    }

    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }

    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }

    time = {
      source  = "hashicorp/time"
      version = "~> 0.12"
    }
  }
}
