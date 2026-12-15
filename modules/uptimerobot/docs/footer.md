## Defaults and unset attributes

Every monitor attribute listed in `monitor_defaults`, and every status page attribute listed in `psp_defaults`, takes the value of the object when it is set and the default otherwise. Write only what differs:

```yaml
monitor_defaults:
  interval: 60
  assigned_alert_contacts:
    - integration: slack
monitors:
  web:     { name: "Web", url: "https://www.example.com" }                         # every default
  api:     { name: "API", url: "https://api.example.com/health", interval: 30 }    # its own interval
  partner: { name: "Partner", url: "https://partner.example.com", assigned_alert_contacts: [] }  # no contacts
```

- **Module defaults**: `type = "HTTP"`, `interval = 300`, `follow_redirections = true`, `check_ssl_errors = true`, `ssl_expiration_reminder = true` and `domain_expiration_reminder = false`. They are only applied where UptimeRobot accepts them: the HTTP settings on HTTP, KEYWORD and API monitors, and the SSL flags on those monitors when the URL is https://. `monitor_defaults` replaces them; set an attribute on a monitor to override both.
- **Lists and objects are replaced, not merged**: a monitor that sets `assigned_alert_contacts`, `region_data` or `tags` does not get the default ones, and a status page that sets `custom_settings` does not get the default settings.
- **Provider defaults**: `auth_type` (`HTTP_BASIC`), `check_ssl_errors`, `ssl_expiration_reminder`, `domain_expiration_reminder` and `follow_redirections` (all `false`) have a default in the provider that applies when the module sends nothing. The module defaults above cover them, except `auth_type`: when adopting monitors whose authentication type is `NONE`, set it in `monitor_defaults` or on the monitor, or the first apply changes it.
- **Most other attributes are not managed when unset**: the provider keeps whatever UptimeRobot has and never corrects their drift. Set them to manage them. An empty list or map is not the same as an unset one: `maintenance_windows = []`, `tags = []` or `custom_fields = {}` clear the remote value.
- **`assigned_alert_contacts` after an import**: the import reads the current assignments into the state, so leaving the input unset plans to remove them. The provider omits a `null` list from the update request, so UptimeRobot keeps the assignments, but the plan is not clean: describe the assignments of an adopted monitor.
- **Status pages**: `custom_settings` and `monitor_sort` are not read back on import in every case. Set `custom_settings` to the current values, and leave `monitor_sort` unset unless you want to change it.

## Import

Objects created in the dashboard or through the API can be adopted. Describe the object under the key you want, then import it **before the first apply**, or the apply creates a duplicate. With a module call named `uptimerobot` (omit the `module.uptimerobot.` prefix when the module is the root module):

| Object | Terraform address | Import ID | Where to find the ID |
|--------|-------------------|-----------|----------------------|
| Monitor group | `module.uptimerobot.uptimerobot_monitor_group.this["<key>"]` | `<group_id>` | `GET /v3/monitor-groups` |
| Alert contact | `module.uptimerobot.uptimerobot_alert_contact.this["<key>"]` | `<alert_contact_id>` | `GET /v3/user/alert-contacts` |
| Integration | `module.uptimerobot.uptimerobot_integration.this["<key>"]` | `<integration_id>` | `GET /v3/integrations` |
| Maintenance window | `module.uptimerobot.uptimerobot_maintenance_window.this["<key>"]` | `<maintenance_window_id>` | `GET /v3/maintenance-windows` |
| Monitor | `module.uptimerobot.uptimerobot_monitor.this["<key>"]` | `<monitor_id>` | `GET /v3/monitors`, or the dashboard URL of the monitor |
| Public status page | `module.uptimerobot.uptimerobot_psp.this["<key>"]` | `<psp_id>` | `GET /v3/psps` |
| Announcement | `module.uptimerobot.uptimerobot_psp_announcement.this["<key>"]` | `<psp_id>:<announcement_id>` | `GET /v3/psps/<psp_id>/announcements` |

The API is `https://api.uptimerobot.com/v3`, authenticated with `Authorization: Bearer <api_key>`; the read-only key is enough to list. With Terraform 1.5 or later, prefer `import` blocks in the root module to `terraform import`, so the imports are reviewed in the plan:

```hcl
import {
  to = module.uptimerobot.uptimerobot_monitor.this["website"]
  id = "800123456"
}
```

After importing, adjust the inputs until `terraform plan` shows no change (see *Unset attributes* above for the attributes that always need a value). Some values are not returned by the API and therefore cannot be imported: the passwords of monitors (`http_password`) and status pages (`password`), the push identity of mobile contacts (`one_signal_user_id`, `device_fingerprint`) and the `icon` and `logo` files of status pages. Setting them after an import is an in-place update.

Pro SMS and voice contacts and the contacts of other members of the organisation cannot be managed: reference them in `assigned_alert_contacts` with `alert_contact_id`. The `uptimerobot_all_alert_contacts` data source lists their IDs.

## Delete behaviour

Removing an entry from an input map destroys the corresponding object in UptimeRobot. Each destroy affects only that object, with these consequences:

- **Monitor**: deleted together with its uptime history, response times and incident log. It cannot be recovered. Pause it with `is_paused = true` to stop checks while keeping the history.
- **Monitor group**: its monitors are not deleted. UptimeRobot moves them to the group whose ID is `monitors_new_group_id`, or to the default group. A group still referenced by a monitor of this module cannot be removed: the plan fails.
- **Alert contact or integration**: it stops being notified by every monitor, including monitors managed elsewhere.
- **Maintenance window**: its monitors stop being silenced at those times.
- **Public status page**: its URL stops working, and a `custom_domain` CNAME pointing at it is left dangling.
- **Announcement**: it disappears from the status page.

**Renaming a key is a delete and a create**: the old object is destroyed and a new one is created, which for a monitor loses its history. Rename keys with a `moved` block in the root module or with `terraform state mv`:

```hcl
moved {
  from = module.uptimerobot.uptimerobot_monitor.this["web"]
  to   = module.uptimerobot.uptimerobot_monitor.this["website"]
}
```

## Lifecycle and Security Notes

- **Secrets are stored in the state**: integration `value` (webhook URLs, tokens), alert contact `value` (email addresses), monitor `http_password` and status page `password` are redacted in plans but stored in plain text in the Terraform state. Use an encrypted backend with restricted access. The `heartbeat_urls` output is sensitive, because anyone who knows the URL can report a job as alive.
- **One owner per object**: an object must be managed by a single module call. Two states managing the same monitor or status page overwrite each other on every apply.
- **Maintenance windows are assigned from the monitor side**: list the window in `monitors[*].maintenance_windows`. Keep the `monitor_ids` of a window for monitors managed elsewhere: listing a monitor of this module there too makes the window and the monitor fight over the assignment.
- **Status pages and `auto_add_monitors`**: with `auto_add_monitors = true` the page shows every current and future monitor of the account, and `monitors` and `monitor_ids` must be empty.
- **Plan limits are enforced by UptimeRobot at apply time**: on the Free plan, `interval` must be at least 300 seconds and `threshold` and `recurrence` must be 0; multi-region checks, custom domains and password-protected pages need a paid plan.
- **`icon` and `logo` are local file paths** on the machine that runs Terraform. In an automated runner without those files, leave them unset: the current images are kept.
- **Names and URLs** are plain text: do not write HTML entities such as `&amp;`.
- **Provider version**: the module requires `uptimerobot/uptimerobot` `>= 1.15.0, < 2.0.0`. A `2.0.0` release was briefly published and then withdrawn by the provider maintainers: keep the upper bound and tell dependency update tools to ignore it.
- The repository does not commit `.terraform.lock.hcl`.

## Examples

For detailed examples, refer to the [module examples](https://github.com/prefapp/tfm/tree/main/modules/uptimerobot/_examples):

- [Basic](https://github.com/prefapp/tfm/tree/main/modules/uptimerobot/_examples/basic) - An email alert contact and two monitors that notify it, within the Free plan limits.
- [Complete](https://github.com/prefapp/tfm/tree/main/modules/uptimerobot/_examples/complete) - Every object the module manages: groups, alert contacts, Slack and webhook integrations, a maintenance window, monitors of every type, public and password-protected status pages and a pinned announcement.
- [Adopt existing](https://github.com/prefapp/tfm/tree/main/modules/uptimerobot/_examples/adopt-existing) - Importing objects created in the dashboard with `import` blocks.

## Resources

- **UptimeRobot**: [https://uptimerobot.com](https://uptimerobot.com)
- **UptimeRobot API v3**: [https://uptimerobot.com/api/v3/](https://uptimerobot.com/api/v3/)
- **UptimeRobot Terraform Provider**: [https://registry.terraform.io/providers/uptimerobot/uptimerobot/latest/docs](https://registry.terraform.io/providers/uptimerobot/uptimerobot/latest/docs)
- **Provider source**: [https://github.com/uptimerobot/terraform-provider-uptimerobot](https://github.com/uptimerobot/terraform-provider-uptimerobot)

## Support

For issues, questions, or contributions related to this module, please visit the [repository's issue tracker](https://github.com/prefapp/tfm/issues).
