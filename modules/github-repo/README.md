<!-- BEGIN_TF_DOCS -->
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
- **Immutable OIDC subject claim outputs**: Exposes the numeric repository and owner-organization IDs plus a ready-made `oidc_subject_claim_prefix`, so cloud trust policies (AWS, Azure, GCP, Vault) need no out-of-band ID lookups.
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

### Consuming the immutable OIDC subject claim

Repositories created on github.com since 2026-07-15 emit their Actions OIDC token with an **immutable** `sub` claim that embeds the numeric owner and repository IDs:

```text
# Legacy (mutable) format
repo:octo-org/octo-repo:ref:refs/heads/main

# Immutable format
repo:octo-org@123456/octo-repo@456789:ref:refs/heads/main
```

The `oidc_subject_claim_prefix` output returns `repo:<org_name>@<org_id>/<repo_name>@<repo_id>` with no ref segment; append `:ref:refs/heads/main`, `:environment:production` or `:*` in the trust policy. The IDs are numeric database IDs, not GraphQL node IDs (`repository_node_id`, `org_node_id`), which must not be used to build the `sub` claim.

```hcl
module "repo" {
  source = "git::https://github.com/prefapp/tfm.git//modules/github-repo"
  config = var.config
}

data "aws_iam_policy_document" "gha_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }
    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        "${module.repo.oidc_subject_claim_prefix}:ref:refs/heads/main",
      ]
    }
  }
}
```

The owner organization is resolved with `data.github_organization`, which needs a token with `read:org`. Set `config.lookup_organization = false` when the owner is a personal account or the token lacks that scope: `org_id`, `org_node_id` and `oidc_subject_claim_prefix` are then `null`, while `org_name` still resolves from `repository_full_name`.

> `repository_id` is the Terraform resource ID, which for this provider is the repository **name**. It is unchanged for backward compatibility; use `repository_database_id` for the numeric ID.

## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.5 |
| <a name="requirement_github"></a> [github](#requirement\_github) | ~> 6.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_github"></a> [github](#provider\_github) | ~> 6.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [github_actions_repository_oidc_subject_claim_customization_template.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/actions_repository_oidc_subject_claim_customization_template) | resource |
| [github_actions_variable.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/actions_variable) | resource |
| [github_branch_default.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/branch_default) | resource |
| [github_branch_protection.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/branch_protection) | resource |
| [github_issue_label.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/issue_label) | resource |
| [github_repository.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/repository) | resource |
| [github_repository_collaborator.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/repository_collaborator) | resource |
| [github_repository_file.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/repository_file) | resource |
| [github_repository_pages.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/repository_pages) | resource |
| [github_repository_topics.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/repository_topics) | resource |
| [github_team_repository.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/team_repository) | resource |
| [github_app.bypasser](https://registry.terraform.io/providers/integrations/github/latest/docs/data-sources/app) | data source |
| [github_organization.this](https://registry.terraform.io/providers/integrations/github/latest/docs/data-sources/organization) | data source |
| [github_team.bypasser](https://registry.terraform.io/providers/integrations/github/latest/docs/data-sources/team) | data source |
| [github_user.bypasser](https://registry.terraform.io/providers/integrations/github/latest/docs/data-sources/user) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_config"></a> [config](#input\_config) | GitHub repository configuration (repository + default branch + files + variables + OIDC + teams + collaborators + pages + labels + branch\_protections) as a single complex object | <pre>object({<br/>    repository = object({<br/>      name                = string<br/>      description         = optional(string, "")<br/>      visibility          = optional(string, "private")<br/>      topics              = optional(list(string), [])<br/>      autoInit            = optional(bool, false)<br/>      archiveOnDestroy    = optional(bool, false)<br/>      allowMergeCommit    = optional(bool, true)<br/>      allowSquashMerge    = optional(bool, true)<br/>      allowRebaseMerge    = optional(bool, true)<br/>      allowAutoMerge      = optional(bool, false)<br/>      deleteBranchOnMerge = optional(bool, false)<br/>      allowUpdateBranch   = optional(bool, false)<br/>      hasIssues           = optional(bool, true)<br/>      hasWiki             = optional(bool, true)<br/>      hasDiscussions      = optional(bool, false)<br/>    })<br/><br/>    default_branch = object({<br/>      branch = string<br/>      rename = optional(bool, false)<br/>    })<br/><br/>    files = optional(list(object({<br/>      branch            = string<br/>      commitMessage     = string<br/>      content           = string<br/>      file              = string<br/>      overwriteOnCreate = optional(bool, true)<br/>    })), [])<br/><br/>    variables = optional(list(object({<br/>      variableName = string<br/>      value        = string<br/>    })), [])<br/><br/>    oidc_subject_claim_customization_template = optional(object({<br/>      useDefault       = optional(bool, true)<br/>      includeClaimKeys = optional(list(string), [])<br/>    }), null)<br/><br/>    lookup_organization = optional(bool, true)<br/><br/>    teams = optional(list(object({<br/>      teamId     = number # Use numeric team ID to remain stable if team slugs change<br/>      permission = string<br/>    })), [])<br/><br/>    collaborators = optional(list(object({<br/>      username   = string<br/>      permission = string<br/>    })), [])<br/><br/>    # GitHub Pages configuration (handled via github_repository_pages resource; input remains for backward compatibility)<br/>    pages = optional(object({<br/>      # buildType: "legacy" (default) or "workflow". Previously set in the deprecated pages block of github_repository; now used in github_repository_pages.<br/>      buildType      = optional(string, "legacy")<br/>      cname          = optional(string, null)<br/>      public         = optional(bool, null)<br/>      https_enforced = optional(bool, null)<br/>      source = optional(object({<br/>        branch = string<br/>        path   = optional(string, "/")<br/>      }), null)<br/>    }), null)<br/><br/>    labels = optional(list(object({<br/>      name        = string<br/>      description = optional(string, null)<br/>      color       = string # 6-digit hex without # (e.g. "d73a4a")<br/>    })), [])<br/><br/>    branch_protections = optional(list(object({<br/>      branch                        = string<br/>      statusChecks                  = optional(list(string), [])<br/>      requiredReviewersCount        = optional(number, 0)<br/>      requiredCodeownersReviewers   = optional(bool, false)<br/>      enforceAdmins                 = optional(bool, false)<br/>      requireSignedCommits          = optional(bool, false)<br/>      requireConversationResolution = optional(bool, false)<br/>      bypassPullRequestAllowances = optional(object({<br/>        # apps  — GitHub App slugs, resolved by data.github_app<br/>        apps = optional(list(string), [])<br/>        # teams — team slugs, resolved by data.github_team<br/>        teams = optional(list(string), [])<br/>        # users — user logins, resolved by data.github_user<br/>        users = optional(list(string), [])<br/>      }), null)<br/>      pushAllowances = optional(object({<br/>        # apps  — GitHub App slugs, resolved by data.github_app<br/>        apps = optional(list(string), [])<br/>        # teams — team slugs, resolved by data.github_team<br/>        teams = optional(list(string), [])<br/>        # users — user logins, resolved by data.github_user<br/>        users = optional(list(string), [])<br/>      }), null)<br/>    })), [])<br/><br/>  })</pre> | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_added_teams"></a> [added\_teams](#output\_added\_teams) | List of teams (by ID) added to the repository |
| <a name="output_branch_protections"></a> [branch\_protections](#output\_branch\_protections) | List of branch protection patterns managed on the repository |
| <a name="output_collaborators"></a> [collaborators](#output\_collaborators) | List of collaborators added to the repository |
| <a name="output_committed_files"></a> [committed\_files](#output\_committed\_files) | List of files that were committed |
| <a name="output_default_branch"></a> [default\_branch](#output\_default\_branch) | Default branch name |
| <a name="output_managed_labels"></a> [managed\_labels](#output\_managed\_labels) | Labels managed by this module in the current run |
| <a name="output_oidc_subject_claim_customization_template"></a> [oidc\_subject\_claim\_customization\_template](#output\_oidc\_subject\_claim\_customization\_template) | OIDC subject claim customization template configuration |
| <a name="output_oidc_subject_claim_prefix"></a> [oidc\_subject\_claim\_prefix](#output\_oidc\_subject\_claim\_prefix) | Immutable OIDC subject claim prefix: repo:<org\_name>@<org\_id>/<repo\_name>@<repo\_id>. Append the ref segment (for example ':ref:refs/heads/main' or ':*') when building a trust policy. Null when the organization is not resolved. |
| <a name="output_org_id"></a> [org\_id](#output\_org\_id) | Numeric GitHub ID of the owner organization. Used in the immutable OIDC subject claim. Null when config.lookup\_organization is false. |
| <a name="output_org_name"></a> [org\_name](#output\_org\_name) | Login of the organization (or user) that owns the repository, taken from the first segment of repository\_full\_name. |
| <a name="output_org_node_id"></a> [org\_node\_id](#output\_org\_node\_id) | GraphQL global node ID of the owner organization. Null when config.lookup\_organization is false. |
| <a name="output_pages"></a> [pages](#output\_pages) | GitHub Pages configuration (if enabled, from github\_repository\_pages resource) |
| <a name="output_repository_database_id"></a> [repository\_database\_id](#output\_repository\_database\_id) | Numeric GitHub ID of the repository (repo\_id). Used in the immutable OIDC subject claim. |
| <a name="output_repository_full_name"></a> [repository\_full\_name](#output\_repository\_full\_name) | Full name (owner/repo) of the repository |
| <a name="output_repository_html_url"></a> [repository\_html\_url](#output\_repository\_html\_url) | URL to the repository on GitHub |
| <a name="output_repository_id"></a> [repository\_id](#output\_repository\_id) | Terraform resource ID of the repository; equals repository\_name. Use repository\_database\_id for the numeric ID. |
| <a name="output_repository_labels"></a> [repository\_labels](#output\_repository\_labels) | List of labels created on the repository |
| <a name="output_repository_name"></a> [repository\_name](#output\_repository\_name) | Name of the created repository |
| <a name="output_repository_node_id"></a> [repository\_node\_id](#output\_repository\_node\_id) | GraphQL global node ID of the repository. Do not use it to build the OIDC sub claim. |
| <a name="output_repository_variables"></a> [repository\_variables](#output\_repository\_variables) | List of repository variables created |
| <a name="output_repository_visibility"></a> [repository\_visibility](#output\_repository\_visibility) | Visibility of the repository |

## Examples

For detailed examples, refer to the [module examples](https://github.com/prefapp/tfm/tree/main/modules/github-repo/_examples):

- [bypass-actors](https://github.com/prefapp/tfm/tree/main/modules/github-repo/_examples/bypass-actors) - Branch protections with independent bypass PR and push allowances
- [pages](https://github.com/prefapp/tfm/tree/main/modules/github-repo/_examples/pages) - GitHub Pages with `cname`, `public` and `https_enforced`

## Provider documentation links

- **github\_repository**: [Terraform GitHub Provider - Repository](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/repository)
- **github\_branch\_protection**: [Terraform GitHub Provider - Branch Protection](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/branch_protection)
- **github\_app data source**: [Terraform GitHub Provider - App](https://registry.terraform.io/providers/integrations/github/latest/docs/data-sources/app)
- **github\_team data source**: [Terraform GitHub Provider - Team](https://registry.terraform.io/providers/integrations/github/latest/docs/data-sources/team)
- **github\_user data source**: [Terraform GitHub Provider - User](https://registry.terraform.io/providers/integrations/github/latest/docs/data-sources/user)

## Support

For issues, questions, or contributions related to this module, please visit the [repository's issue tracker](https://github.com/prefapp/tfm/issues).
<!-- END_TF_DOCS -->
