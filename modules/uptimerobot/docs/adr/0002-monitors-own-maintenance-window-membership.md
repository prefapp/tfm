# 0002 — Monitors own their maintenance window membership

UptimeRobot stores the relation between monitors and maintenance windows on both sides: a monitor has `maintenance_window_ids` and a window has `monitor_ids`. Managing it on both sides in one state creates a dependency cycle, and on separate sides makes them overwrite each other.

Monitors of this module join a window by listing its key in `monitors[*].maintenance_windows`; the window leaves its `monitor_ids` to the provider. The window side was the alternative, and it reads naturally ("this window silences these monitors"), but it would make the window depend on the monitors while monitors already depend on the windows. It would also put a monitor's behaviour outside its own entry. Status pages keep their list of monitors, because monitors have no attribute for them.

A window still accepts `monitor_ids` for monitors managed elsewhere. Listing a monitor of this module there too is a misconfiguration that the plan cannot detect, so it is documented instead.
