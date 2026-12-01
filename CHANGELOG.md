# Changelog

## 0.25.0 — Combined advanced preview
- Advanced task planning: priorities, checklists, dependencies, repeat-on-completion and Gantt.
- Project tabs, reorderable tool navigation, project icons, startup destination and compact window.
- Local profile/contact labels, shared document comments, assignment and save history.
- Declarative rules, extension manifests, Pomodoro, PDF export/import as attachment, optional localhost AI connector.
- Curated catalog, website source and Android/Linux preview pipelines.
- Preview limitations and compatibility: see docs/advanced-update.md. Not a stable 1.0 release.


## 0.16.3 — Clipped glass navigation
- Local clipped Material surfaces keep list tile ink and borders within panels.
- Scrolling navigation rows own their ink, use consistent spacing and stay inside a hard-clipped viewport.
- Clip card and drawer surfaces; preserve wallpaper, theme and corner customizations.
- Add a regression test for rounded glass navigation during scrolling.


## 0.16.2 — Single instance on Windows
- Native session mutex acquired before Flutter initializes storage and tray.
- Repeated launches restore the existing window rather than initialize another process.
- CI tests launching the installed executable again while its original window is hidden.
- Close existing older instances before upgrading; no forced termination of user processes.


## 0.16.1 — Responsive and tray polish
- Scrollable workspace header and lazy idea list; compact controls, collapsible sidebar, responsive calendar, safer dropdowns and image previews.
- Cache theme construction and thumbnail decoding; persist appearance slider settings once per interaction; reduce redundant sync comparisons.
- Grouped native context menu with dashboard, quick notes, appearance, settings, lock/unlock and safe hide/exit. Respect Windows system menu styling.
- Prevent hiding or exiting on a failed local save. Narrow-window regression tests; manual native tray and performance testing pending.


## 0.16.0 — Workspace Hub preview
- Configurable dashboard, Focus Mode, command palette, split views, statistics, timeline and custom fields.
- Local note spaces and reusable themes/templates.
- Confirmed SHA-256 checked installer download, advance reminders, reduced redundant notifications.
- Isolated shared documents and owner/editor/viewer roles; server deployment and integration pending.


## 0.11.1 — Global appearance
- Global wallpaper and theme across Flutter pages, menus, dialogs and lock screen; private wallpaper hidden while locked.
- Custom RGB/HEX accent, gradient, five presets, light/dark/system, three panel styles, panel and wallpaper blur, corner radius, borders, text scale, font family, density, sidebar width and reduced motion.
- Theme import/export and reset; settings persist locally without changing workspace records.
- Native OS dialogs, tray, camera video, QR contrast and Windows installer retain platform-specific rendering.

## 0.11.0 — Creative and system preview
- Adds project views, deadlines, links, drawing, archive, quick capture, attachments, voice notes and search filters.
- Adds local encrypted backups, update discovery, startup toggle, shortcut preferences, reminders, Markdown import and partial German translations.
- Adds Windows installer packaging to the new build pipeline and opt-in Android/Linux build workflows.
- See docs/creative-update.md for limits and pending collaboration, widgets and platform testing.

Changes documented here are source changes unless an actual build or test result is explicitly stated.

## 0.7.1 — Relay and project polish
- Uploaded the encrypted protocol v2 Worker to Cloudflare and enabled its workers.dev subdomain.
- Added required per-IP request and workspace-creation rate limits; reduced presence writes.
- Configured the client default relay URL, with build-time override and local-only option.
- Redesigned README and documentation illustrations; retained Telegram and monobank links.
- Added contribution guide, security policy and issue templates.
- Public HTTP health, native builds and end-to-end device tests remain unverified.

## 0.7.0 — Source preview
- 0.3: encrypted local SQLite and client-side encrypted sync.
- 0.4: Markdown editor, images, tags, pins, trash, history and templates.
- 0.5: export/import, backup, native sharing and AI handoff.
- 0.6: Glass settings, custom background and partial translations.
- 0.7: desktop tray and quick capture.

## 0.2.0
- Device pairing, offline merge, app password and system authentication prototype.

## 0.1.0
- Initial Flutter workspace, folders, search, favorites and clipboard sharing.
