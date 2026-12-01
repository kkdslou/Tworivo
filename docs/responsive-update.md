# 0.16.1 responsive preview

The right workspace uses one scrollable sliver list and compact card actions at narrow widths. Side navigation can be collapsed and restored; short windows scroll the header with the list. Calendar switches to an agenda on narrow windows or large text scaling. Image previews are bounded and invalid base64 is handled. Theme construction is cached, appearance sliders only persist at release, and sync comparison is throttled while a debounce is pending.

Native tray right-click has grouped quick actions, dashboard, notes, appearance, system settings, sync, lock, hide and exit. It follows Windows/Linux native menu rendering; custom Flutter glass styling is not applied to the native popup. Close/hide flushes local saves, and save failure keeps the window available. The minimum desktop window size is 360 x 300 logical pixels.

Regression tests cover narrow and short layouts. Real Windows tray interactions, manual UI inspection, runtime benchmarks and long-running sync testing remain pending. No guarantee that every bug has been eliminated.
