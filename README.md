<div align="center">
  <img src="docs/banner.svg" alt="Tworivo — a space for your ideas" width="100%">

  <p><strong>Pomyśl. Zapisz. Stwórz.</strong><br>Think. Capture. Create.</p>

  ![Stage](https://img.shields.io/badge/stage-early_development-8b7cf6?style=flat-square)
  ![Flutter](https://img.shields.io/badge/Flutter-Dart-54C5F8?style=flat-square)
  ![Platforms](https://img.shields.io/badge/targets-Windows%20%7C%20Android%20%7C%20Linux-6055a5?style=flat-square)

  [Features](#features) · [Roadmap](#roadmap) · [Development](#development) · [Support](#support) · [Telegram](https://t.me/kkdslouprojects)
</div>

## About

Tworivo is a personal workspace for ideas, notes and creative projects. Capture a thought on any device, organize it into folders, and prepare selected ideas for your favorite AI assistant. Inspired by the Polish word *tworzyć* — to create.

The goal is a free, distraction-free workspace with a translucent Glass interface and offline-first architecture.

> **0.7.0 — source preview.** Windows, Android and Linux runners, Flutter builds, real-device sync tests and production review are pending. No installer yet.

## Features

| Feature | Status |
| --- | --- |
| Glass interface with adaptive navigation and light/dark themes | Initial implementation |
| Create, edit, delete, favorite and search ideas | Initial implementation |
| Projects and folders | Initial implementation |
| Copy individual, selected or visible ideas as Markdown | Initial implementation |
| Encrypted SQLite local storage | Source implementation |
| Device pairing, encrypted offline sync | Source implementation; server configuration required |
| App password and OS-native authentication | Prototype, platform setup required |
| Accounts and recovery | Planned |
| Markdown editor, images, tags, pins, trash, history and templates | Source implementation |
| Native share, TXT/MD/JSON, import and manual backup | Source implementation |
| AI copy and open (ChatGPT / Claude / Gemini) | Source implementation |
| Glass customization, backgrounds, partial EN/UK/PL | Source implementation |
| Desktop tray and quick capture | Source implementation; native testing pending |
| Shared links with access controls | Planned |

AI handoff copies selected content and opens the chosen service; nothing is submitted automatically. Exported files and backups are plaintext. Keep them private.

## Roadmap

- **0.1 — Foundation:** local workspace, editing, organization and AI-ready copy.
- **0.2 — Sync:** one-time device pairing, offline snapshot merge, device management and local app lock (prototype).
- **0.3 — Reliability:** encrypted SQLite and encrypted sync protocol.
- **0.4 — Editor:** Markdown, tags, images, pins, trash, history and templates.
- **0.5 — Sharing:** native sharing, TXT/MD/JSON exports, imports and AI handoff.
- **0.6 — Appearance:** Glass controls, colors, backgrounds and initial translations.
- **0.7 — Desktop background:** system tray, quick capture and sync controls.
- **0.8 — Platforms:** native runners and real-device tests.
- **0.9 — Polish:** automated backups, recovery, bug fixes and updates.
- **1.0 — Release:** stable installers and production security review.

## Development

Install Flutter (stable) and the native development prerequisites for your platform from [docs.flutter.dev](https://docs.flutter.dev/get-started/install).

The repository currently contains the shared Dart source, not generated native platform runners. To initialize them locally:

```sh
git clone https://github.com/kkdslou/Tworivo.git
cd Tworivo
flutter create --platforms=windows,android,linux --project-name tworivo --org com.tworivo .
flutter pub get
flutter analyze
flutter test
```

If scaffolding changes tracked files, review the diff and retain the project's custom source and configuration. Run locally with `flutter run -d windows`, `flutter run -d linux` or an available Android device ID. Native SDKs must be installed on the corresponding host.

CI builds and release packaging are intentionally deferred. No automatic GitHub Actions workflow is included.

## Architecture

- Flutter + Dart: shared responsive interface.
- Local repository: encrypted snapshot in SQLite, with key in OS secure storage and migration from old preferences.
- Sync prototype: AES-GCM encrypted snapshots, authenticated HTTPS relay, per-device credentials, revision compare-and-swap and three-way snapshot merging. See [server setup](server/README.md).
- No embedded API secrets or automatic AI uploads. App-lock verifier, device token and encryption keys use OS secure storage. App password protects the interface; it is not a full disk encryption key.

See [architecture notes](docs/architecture.md).

## Support

Tworivo is intended to be free to use. Donations are completely optional.

[![Support the developer](https://img.shields.io/badge/Support%20the%20developer-monobank-171717?style=for-the-badge)](https://send.monobank.ua/jar/A2U3KDAYw)

[![Telegram projects](https://img.shields.io/badge/Telegram-Developer%20projects-229ED9?style=for-the-badge&logo=telegram&logoColor=white)](https://t.me/kkdslouprojects)

Follow the developer's [project channel](https://t.me/kkdslouprojects) for news and updates.

## License

A source-code license has not yet been selected. Public repository access does not itself grant redistribution rights.
