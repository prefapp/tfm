# Example: GitHub Pages with a custom domain, public access and enforced HTTPS
#
# `public`, `https_enforced` and `cname` are all optional. `public` and
# `https_enforced` default to null, leaving the decision to the provider.

terraform {
  required_version = ">= 1.5"
  required_providers {
    github = {
      source  = "integrations/github"
      version = "~> 5.0"
    }
  }
}

variable "github_token" {
  type      = string
  sensitive = true
}

provider "github" {
  token = var.github_token
}

module "test" {
  source = "./../.."

  config = {
    repository = {
      name        = "pages-repo"
      description = "Example of the github-repo module with GitHub Pages."
      visibility  = "public"
    }

    default_branch = {
      branch = "main"
    }

    pages = {
      buildType      = "legacy"
      cname          = "docs.example.com"
      public         = true
      https_enforced = true
      source = {
        branch = "main"
        path   = "/docs"
      }
    }
  }
}
