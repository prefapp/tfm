# **GitHub Repository Terraform Module**

## Overview

This module provisions and configures a single GitHub repository with all standard settings (merge strategies, visibility, topics, auto-init, etc.), sets the default branch, and manages issue labels using a single strongly-typed `config` object.

It is designed for Prefapp's Internal Developer Platform and automated repository provisioning pipelines. The module accepts input directly from external programs via JSON (`terraform.tfvars.json` or `jsondecode`).

## Key Features

- **Single complex object**: All repository and default-branch settings live in one `config` variable.
- **Full GitHub repository settings**: Merge strategies, visibility, topics, auto-init, archive on destroy, wiki, discussions, etc.
- **Default branch management**: Set or rename the default branch. Requires `autoInit = true` (so the initial branch exists) or a pre-existing branch in the repository.
- **Issue label management**: Create and manage repository issue labels with name, description, and hex color.
- **Legacy branch protections**: Manage per-branch protection rules (required reviewers, status checks, signed commits, admin enforcement) via the `branch_protections` field.
- **JSON-native**: Perfect for programmatic generation from external systems.
- **Full validation**: Enforces required fields and valid values at plan time.
- **Clean outputs**: Every important value exposed as a separate output.
- **GitHub Pages support**: Enable and configure GitHub Pages (`buildType`, custom `cname`, `public`, `https_enforced`, and `source` branch/path) directly in the top-level `config` object — consistent with `default_branch`, `files`, `teams`, etc. `public` and `https_enforced` are optional and left to the provider when unset; `cname` is not required. Pages settings are managed by the dedicated `github_repository_pages` resource, so the `pages` attribute of `github_repository` is ignored via `lifecycle.ignore_changes`.

## Basic Usage

### Using `terraform.tfvars.json` (recommended)

```hcl
module "repository" {
  source = "git::https://github.com/prefapp/tfm.git//modules/github-repo"

  config = var.config   # Terraform automatically loads terraform.tfvars.json
}
```

### With teams, collaborators, and OIDC (inline configuration)

```hcl
module "repository" {
  source = "git::https://github.com/prefapp/tfm.git//modules/github-repo"

  config = {
    repository = {
      name        = "my-repo"
      description = "My repository"
      visibility  = "private"
      topics      = ["terraform", "iac"]
      autoInit    = true
    }

    default_branch = {
      branch = "main"
    }

    teams = [
      { teamId = 123456, permission = "push" },
      { teamId = 789012, permission = "maintain" },
    ]

    collaborators = [
      { username = "octocat", permission = "push" },
    ]

    oidc_subject_claim_customization_template = {
      useDefault       = false
      includeClaimKeys = ["repo", "ref", "job_workflow_ref"]
    }
  }
}
```

### With branch protections

```hcl
module "repository" {
  source = "git::https://github.com/prefapp/tfm.git//modules/github-repo"

  config = {
    repository = {
      name     = "my-repo"
      autoInit = true
    }

    default_branch = {
      branch = "main"
    }

    branch_protections = [
      {
        branch                        = "main"
        statusChecks                  = ["ci/tests", "ci/lint"]
        requiredReviewersCount        = 1
        requiredCodeownersReviewers   = false
        enforceAdmins                 = false
        requireSignedCommits          = false
        requireConversationResolution = true
      },
    ]
  }
}
```

### With branch protections + bypass actors

```hcl
module "repository" {
  source = "git::https://github.com/prefapp/tfm.git//modules/github-repo"

  config = {
    repository = {
      name     = "my-repo"
      autoInit = true
    }

    default_branch = {
      branch = "main"
    }

    branch_protections = [
      {
        branch                        = "main"
        requiredReviewersCount        = 1
        # Actors that can bypass pull request requirements
        # (apps are GitHub App slugs, resolved via data.github_app)
        bypassPullRequestAllowances = {
          apps  = ["<app-slug>"]
          teams = ["my-team-slug"]
          users = ["some-user"]
        }
        # Actors that can bypass push restrictions (set independently)
        pushAllowances = {
          teams = ["ci-bot-team"]
        }
      },
    ]
  }
}
```

### With issue labels

```hcl
module "repository" {
  source = "git::https://github.com/prefapp/tfm.git//modules/github-repo"

  config = {
    repository = {
      name     = "my-repo"
      autoInit = true
    }

    default_branch = {
      branch = "main"
    }

    labels = [
      {
        name        = "bug"
        description = "Something isn't working"
        color       = "d73a4a"
      },
      {
        name        = "enhancement"
        description = "New feature or request"
        color       = "a2eeef"
      },
      {
        name  = "documentation"
        color = "0075ca"
      },
    ]
  }
}
```
