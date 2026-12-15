# Architecture Decision Records

- [0001: Maintained Static Option Lists](0001-maintained-static-option-lists.md) — validate service offers and disk limits from a module-owned OVHcloud snapshot during plan.
- [0002: Guard Managed Resource Deletion](0002-guard-managed-resource-deletion.md) — use destroy-time `terraform_data` guards for managed child resources that OVHcloud's cluster protection does not cover.
- [0003: Manage avnadmin Credentials](0003-manage-avnadmin-credentials.md) — map OVHcloud's built-in administrator and publish its credentials to OKMS, as `ovh-mysql` does.
