output "repository_id" {
  description = "Terraform resource ID of the repository; equals repository_name. Use repository_database_id for the numeric ID."
  value       = github_repository.this.id
}

output "repository_database_id" {
  description = "Numeric GitHub ID of the repository (repo_id). Used in the immutable OIDC subject claim."
  value       = github_repository.this.repo_id
}

output "repository_node_id" {
  description = "GraphQL global node ID of the repository. Do not use it to build the OIDC sub claim."
  value       = github_repository.this.node_id
}

output "org_name" {
  description = "Login of the organization (or user) that owns the repository, taken from the first segment of repository_full_name."
  value       = local.owner_name
}

output "org_id" {
  description = "Numeric GitHub ID of the owner organization. Used in the immutable OIDC subject claim. Null when config.lookup_organization is false."
  value       = var.config.lookup_organization ? data.github_organization.this[0].id : null
}

output "org_node_id" {
  description = "GraphQL global node ID of the owner organization. Null when config.lookup_organization is false."
  value       = var.config.lookup_organization ? data.github_organization.this[0].node_id : null
}

output "oidc_subject_claim_prefix" {
  description = "Immutable OIDC subject claim prefix: repo:<org_name>@<org_id>/<repo_name>@<repo_id>. Append the ref segment (for example ':ref:refs/heads/main' or ':*') when building a trust policy. Null when the organization is not resolved."
  value = var.config.lookup_organization ? format(
    "repo:%s@%s/%s@%s",
    local.owner_name,
    data.github_organization.this[0].id,
    github_repository.this.name,
    github_repository.this.repo_id,
  ) : null
}

output "repository_name" {
  description = "Name of the created repository"
  value       = github_repository.this.name
}

output "repository_full_name" {
  description = "Full name (owner/repo) of the repository"
  value       = github_repository.this.full_name
}

output "repository_html_url" {
  description = "URL to the repository on GitHub"
  value       = github_repository.this.html_url
}

output "repository_visibility" {
  description = "Visibility of the repository"
  value       = github_repository.this.visibility
}

output "default_branch" {
  description = "Default branch name"
  value       = github_branch_default.this.branch
}

output "committed_files" {
  description = "List of files that were committed"
  value       = [for f in var.config.files : f.file]
}

output "repository_variables" {
  description = "List of repository variables created"
  value       = [for v in var.config.variables : v.variableName]
}

output "oidc_subject_claim_customization_template" {
  description = "OIDC subject claim customization template configuration"
  value       = var.config.oidc_subject_claim_customization_template
}

output "added_teams" {
  description = "List of teams (by ID) added to the repository"
  value       = [for t in var.config.teams : t.teamId]
}

output "collaborators" {
  description = "List of collaborators added to the repository"
  value       = [for c in var.config.collaborators : c.username]
}

output "pages" {
  description = "GitHub Pages configuration (if enabled, from github_repository_pages resource)"
  value       = length(github_repository_pages.this) > 0 ? github_repository_pages.this[0] : null
}
output "repository_labels" {
  description = "List of labels created on the repository"
  value       = [for l in var.config.labels : trimspace(l.name)]
}

output "managed_labels" {
  description = "Labels managed by this module in the current run"
  value       = [for l in var.config.labels : trimspace(l.name)]
}

output "branch_protections" {
  description = "List of branch protection patterns managed on the repository"
  value       = keys(github_branch_protection.this)
}
