# 0001 — One composite module with references by key

Monitors, groups, alert contacts, integrations, maintenance windows, status pages and announcements are managed by one composite module, and reference each other by the keys of the input maps instead of by numeric IDs.

The alternative was one module per object type, as the provider is organised. UptimeRobot objects are rarely useful alone: a monitor needs its contacts, a status page its monitors. Split modules would need the numeric IDs of the objects created by the other states, which do not exist until those states are applied, so a configuration could not be written in one go and every reference would be a plain number that nothing validates. One module resolves the keys inside a single plan and validates every reference before anything is changed.

The cost is a larger state, and that an object can only be referenced by key from the same module call. Objects managed by another call, or outside Terraform, are referenced by ID (`group_id`, `alert_contact_id`, `maintenance_window_ids`, `monitor_ids`, `psp_id`), and the module exposes its IDs as outputs for that purpose. Moving to split modules later would mean moving every object between states.
