terraform {
  required_providers {
    ovh = {
      source  = "ovh/ovh"
      version = ">= 2.20.0, < 3.0.0"
    }
  }
}

provider "ovh" {}

module "dns" {
  source = "../.."

  zone_name = "example.com"

  records = {
    www = {
      subdomain = "www"
      fieldtype = "CNAME"
      target    = "example.com."
    }
    spf = {
      subdomain = ""
      fieldtype = "TXT"
      target    = "\"v=spf1 -all\""
      ttl       = 3600
    }
  }
}
