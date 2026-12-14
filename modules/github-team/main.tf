# Create the GitHub Team
resource "github_team" "this" {
  name           = var.config.group.name
  description    = var.config.group.description
  privacy        = var.config.group.privacy
  parent_team_id = var.config.group.parentTeamId
}

# Add team memberships
resource "github_team_membership" "members" {
  for_each = {
    for m in var.config.group_members : trimspace(m.username) => m
  }

  team_id  = github_team.this.id
  username = trimspace(each.value.username)
  role     = "member"

  # GitHub always reports organization owners as team maintainers, so the role
  # never converges to "member" for them and every plan shows a perpetual
  # "maintainer" -> "member" diff. The role is only set on creation.
  lifecycle {
    ignore_changes = [role]
  }
}
