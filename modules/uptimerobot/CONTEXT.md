# uptimerobot

Owns the monitoring setup of an UptimeRobot account, or of the part of it given to one caller: monitors, monitor groups, alert contacts, integrations, maintenance windows, public status pages and their announcements.

Terms below are specific to this module. Cross-cutting vocabulary (Firestartr, ghaps,
`config`, CR, module contract, state boundary, composite module) lives in the root
[`CONTEXT.md`](../../CONTEXT.md); [`CONTEXT-MAP.md`](../../CONTEXT-MAP.md) lists the
other contexts.

## Language

**monitor**:
A check that UptimeRobot runs at a fixed `interval` against a target (HTTP, KEYWORD, PING, PORT, DNS, API, UDP), or a URL that a job must call (HEARTBEAT). Its uptime history belongs to it and is lost when it is deleted.
_Avoid_: check, probe

**key**:
The name of an entry in one of the input maps. It identifies the object in the Terraform state and is how the other objects of the module reference it. It is never sent to UptimeRobot; renaming it replaces the object.
_Avoid_: name (that is the display name in UptimeRobot), ID

**alert contact**:
A personal notification target of the account owner: an email address or a mobile app. Pro SMS and voice contacts are alert contacts too, but are only referenced by ID, never managed.
_Avoid_: recipient, notification

**integration**:
A third-party notification channel (Slack, webhook, PagerDuty, Microsoft Teams…). Monitors assign it exactly like an alert contact, through the same `assigned_alert_contacts` list.

**assignment**:
An item of `assigned_alert_contacts`: one alert contact or integration notified by one monitor, with its own `threshold` (delay before the first notification) and `recurrence` (repeat interval while the incident lasts).
_Avoid_: subscription

**maintenance window**:
A recurring or one-off period during which the monitors assigned to it do not raise incidents. Monitors of this module own their membership.
_Avoid_: downtime (UptimeRobot uses it for real outages)

**PSP**:
A public status page, the name the provider and the API use. It shows the state of a set of monitors and may carry announcements.
_Avoid_: dashboard

**default**:
A value in `monitor_defaults` or `psp_defaults` (or a module default behind them) used by every monitor or status page that does not set the attribute itself. Lists and objects are replaced, never merged.
_Avoid_: template, base, inheritance

**unmanaged attribute**:
An optional attribute left unset, with no default, that the provider does not manage: it keeps its remote value and never corrects its drift. Attributes with a provider default are not unmanaged when unset: they are reset to the default.
