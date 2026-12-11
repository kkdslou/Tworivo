<div align="center">
  <img src="docs/banner.svg" alt="Tworivo — a space for your ideas" width="100%">
  <br>
  <strong>Think. Capture. Create.</strong>
  <br>
  <sub>Pomyśl. Zapisz. Stwórz.</sub>
  <br><br>

  <a href="#development-status"><img src="https://img.shields.io/badge/version-0.25.0-9b87f5?style=for-the-badge" alt="Version 0.25.0"></a>
  <img src="https://img.shields.io/badge/status-source%20preview-6c5ca9?style=for-the-badge" alt="Source preview">
  <a href="https://flutter.dev/"><img src="https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter"></a>
  <a href="https://developers.cloudflare.com/workers/"><img src="https://img.shields.io/badge/Cloudflare-F48120?style=for-the-badge&logo=cloudflare&logoColor=white" alt="Cloudflare"></a>

  <br>

  <a href="https://kkdslou.github.io/Tworivo/">Website &amp; downloads</a> · <a href="#features">Features</a> · <a href="#platforms">Platforms</a> · <a href="#synchronization">Sync</a> · <a href="#development-status">Roadmap</a> · <a href="#getting-started">Development</a> · <a href="#community">Community</a>

  <br><br>

  <a href="https://t.me/kkdslouprojects"><img src="https://img.shields.io/badge/Telegram-Project%20updates-229ED9?style=for-the-badge&logo=telegram&logoColor=white" alt="Telegram channel"></a>
  <a href="https://send.monobank.ua/jar/9bu5kLr3mu"><img src="https://img.shields.io/badge/monobank-Support%20the%20developer-171717?style=for-the-badge" alt="Optional donation"></a>
</div>

---

## A little space for your next big idea.

Tworivo is a free-to-use personal workspace in development for ideas, notes, creative projects and everything in between. Its name is inspired by the Polish word *tworzyć* — to create.

Write on your PC, continue on your phone, organize a project and share only the ideas you choose. A Glass-inspired interface keeps the focus on your work.

> [!NOTE]
> **V0.25.0 preview.** Windows, Android and Linux builds are available in [Releases](https://github.com/kkdslou/Tworivo/releases). Linux AppImage packaging is being validated. Real-device synchronization and cross-distribution testing remain pending.

<div align="center">
  <img src="docs/workspace-preview.svg" width="100%" alt="Illustrated design concept showing the Tworivo workspace, project navigation, note editor, and mobile layout">
  <br><sub>Illustrated interface concept — not a screenshot of a running build.</sub>
</div>

## Features

<table>
<tr>
<td width="50%" valign="top">

### Your creative workspace

- Projects, folders and ideas
- Search, tags and favorites
- Pin important ideas
- Idea status and templates
- Trash with manual restore and permanent deletion

</td>
<td width="50%" valign="top">

### An editor built for ideas

- Markdown formatting and preview
- Headings, lists and checklists
- Image attachment support
- Last 10 title/body edit versions
- Templates for games, apps and websites

</td>
</tr>
<tr>
<td valign="top">

### Share what matters

- Copy one, selected or all active ideas
- Export TXT, Markdown and JSON
- Import files and create manual backups
- Copy and open ChatGPT, Claude or Gemini
- Native share where supported

</td>
<td valign="top">

### Make it yours

- Light and dark themes
- Adjustable Glass blur and opacity
- Six accent colors
- Custom backgrounds
- Initial English, Ukrainian and Polish translations

</td>
</tr>
<tr>
<td valign="top">

### Connected and offline

- One-time pairing codes and QR
- Automatic sync attempts on reconnect
- Encrypted local SQLite snapshots
- Conflict copies for concurrent edits
- Connected device management

</td>
<td valign="top">

### Quick access and privacy

- Local app password
- OS-native authentication where supported
- Desktop tray and close-to-tray option
- Ctrl + Shift + N quick capture
- Lock and sync controls

</td>
</tr>
</table>

All items above describe source implementations, not certified platform compatibility. AI handoff copies your selected content to the clipboard and opens the service; nothing is submitted automatically.

## Workspace Hub update

Dashboard, focus mode, command palette, split views, timeline, project statistics, local note spaces, custom fields and reusable themes/templates. Windows update downloads require confirmation and a release digest. Shared encrypted documents have separate permissions; server rollout and integration testing pending. [Scope and limitations](docs/hub-update.md).

## Global customization

Shared appearance across every in-app route, editor, calendar, Kanban, Mind Map, Canvas, settings and dialogs. Customize accent by RGB/HEX, gradients, wallpaper fit/dim/blur, surface styles, panel blur, corners, borders, density, sidebar width, text scale, font family and reduced motion. Theme presets and JSON import/export do not export private images or workspace data. Native OS dialogs and the installer retain their own look.

## Creative and system update

Kanban, calendar, progress, linked Mind Map, drawing Canvas, archive, quick notes, bounded attachments and voice notes, enhanced search, encrypted daily backups, Windows startup and configurable shortcuts, reminders while running, update checking and Markdown folder import. See [scope and limitations](docs/creative-update.md).

## Platforms

| Platform | Distribution | Current status |
| :--- | :--- | :--- |
| Windows | EXE installer | Preview; unsigned |
| Android | APK | Preview; test signing key |
| Linux | AppImage x86_64 / tar.gz | Preview; AppImage build and distro testing |

One Flutter codebase; platform-specific setup is described in [Platform notes](docs/platforms.md). Windows build and installer workflows are included. Android and Linux preview builds run in GitHub Actions. Their runtime remains unverified. See [Linux AppImage notes](docs/linux-appimage.md).

## Synchronization

<div align="center">
  <img src="docs/sync-diagram.svg" width="100%" alt="Windows, Android and Linux communicate via encrypted snapshots through the Cloudflare sync relay">
</div>

The architecture is designed for devices on different internet connections, including Wi-Fi and mobile data. Ideas remain local when offline, then the client attempts to merge changes on reconnection or resume. While the app is running, it also polls periodically. Android background execution is not yet guaranteed.

| Layer | Design |
| :--- | :--- |
| Local storage | SQLite + AES-256-GCM encrypted payload |
| Sync | HTTPS + client-side AES-GCM encrypted snapshots |
| Pairing | Expiring, single-use invitation and local workspace key |
| Server | Cloudflare Workers + SQLite Durable Object per workspace |
| Access | Per-device credentials, revocation and request rate limits |

**Beta endpoint:** `https://tworivo-sync.eraweb.workers.dev`  
**Health route:** [`/health`](https://tworivo-sync.eraweb.workers.dev/health) · Public reachability not yet verified.

Security boundaries matter: device metadata is visible to the relay, local keys depend on the OS keychain, and app lock is an interface gate rather than password-bound disk encryption. Exported files and manual backups are plaintext. Do not share a pairing code or use this preview as your only copy of important data.

[Server setup](server/README.md) · [Architecture](docs/architecture.md) · [Security policy](SECURITY.md)

## Development status

| Version | Milestone | Status |
| :--- | :--- | :--- |
| 0.1 | Foundation | Source committed |
| 0.2 | Pairing and app lock | Source committed |
| 0.3 | Encrypted storage and sync | Source committed |
| 0.4 | Editor and idea organization | Source committed |
| 0.5 | Sharing, import and export | Source committed |
| 0.6 | Glass personalization | Source committed |
| 0.7 | Desktop tray and quick capture | Source committed |
| **0.7.1** | **Cloudflare relay and project polish** | **Worker uploaded; integration pending** |
| 0.8 | Native platform setup and tests | Next |
| 0.9 | Recovery, localization, polish and updates | Planned |
| 1.0 | Public release | Planned |

[Full changelog](CHANGELOG.md)

## Getting started

This repository currently contains shared Flutter source code. Install the stable Flutter SDK and native prerequisites for your operating system first.

```sh
git clone https://github.com/kkdslou/Tworivo.git
cd Tworivo
flutter create --platforms=windows,android,linux --project-name tworivo --org com.tworivo .
flutter pub get
flutter analyze
flutter test
```

Review generated files before running; keep the existing custom source and project configuration. Configure Android permissions, native authentication and Linux desktop dependencies as documented in [Platform notes](docs/platforms.md).

For a local development run after platform setup:

```sh
flutter run -d windows
```

Use `-d linux` or an Android device ID on the corresponding host. The relay URL is a configurable build-time setting; `--dart-define=TWORIVO_SYNC_URL=` disables network sync for local-only testing. No release packaging is performed automatically.

## Repository

```text
Tworivo/
├── assets/              Tray icons
├── docs/                Design, architecture and platform notes
├── lib/                 Flutter application and local services
├── server/              Cloudflare synchronization relay
├── test/                Workspace, merge and encryption tests
├── CHANGELOG.md         Version history
├── CONTRIBUTING.md      Development and testing guide
├── SECURITY.md          Security reporting and known limitations
└── README.md
```

## Community

Tworivo is intended to remain free to use, with optional support from the community.

<div align="center">
  <a href="https://t.me/kkdslouprojects"><img src="https://img.shields.io/badge/Follow%20the%20projects-Telegram-229ED9?style=for-the-badge&logo=telegram&logoColor=white" alt="Follow the developer's projects"></a>
  <a href="https://send.monobank.ua/jar/9bu5kLr3mu"><img src="https://img.shields.io/badge/Support%20development-monobank-171717?style=for-the-badge" alt="Voluntary monobank donations"></a>
  <a href="https://github.com/kkdslou/Tworivo/issues"><img src="https://img.shields.io/badge/Feedback-GitHub%20Issues-444444?style=for-the-badge&logo=github" alt="GitHub Issues"></a>
</div>

## License

A source-code license has not yet been selected. Public repository access does not itself grant permission to redistribute the code.

---

<div align="center">
  <strong>Tworivo</strong> · Your ideas. Your space.
</div>


## Advanced workspace preview

See [combined preview features and limitations](docs/advanced-update.md). The installer is unsigned; platform builds and live collaboration still require validation. [Website & downloads](https://kkdslou.github.io/Tworivo/) (GitHub Pages deployment required) · [Website source](site/index.html) · [Official releases](https://github.com/kkdslou/Tworivo/releases).
