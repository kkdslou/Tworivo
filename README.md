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

> Early development. No installers or releases are available yet. V0.2 includes an untested device-pairing and sync prototype; the server is not deployed and platform runners are not generated. Account recovery is planned.

## Features

| Feature | Status |
| --- | --- |
| Glass interface with adaptive navigation and light/dark themes | Initial implementation |
| Create, edit, delete, favorite and search ideas | Initial implementation |
| Projects and folders | Initial implementation |
| Copy individual, selected or visible ideas as Markdown | Initial implementation |
| Local offline persistence | Initial implementation |
| Device pairing, management and offline sync | Prototype, not deployed |
| App password and OS-native authentication | Prototype, platform setup required |
| Accounts and recovery | Planned |
| Native share sheet, file export and direct AI handoff | Planned |
| Shared links with access controls | Planned |

Copying for ChatGPT, Claude or other assistants uses the clipboard; no content is automatically sent to an external service.

## Roadmap

- **0.1 — Foundation:** local workspace, editing, organization and AI-ready copy.
- **0.2 — Sync:** one-time device pairing, offline snapshot merge, device management and local app lock (prototype).
- **0.3 — Platforms:** test Windows, Android and Linux runners.
- **0.4 — Sharing:** native sharing, TXT/MD/JSON export and private sharing links.
- **1.0 — Release:** accessibility, localization, backups, security and stable installers.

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
- Local repository: JSON snapshot persisted through shared_preferences for the first prototype; migrate to a transactional database before production sync.
- Sync prototype: authenticated HTTPS relay, per-device credentials, revision compare-and-swap and three-way snapshot merging. See [server setup](server/README.md).
- No embedded API secrets or automatic AI uploads. App-lock verifier and device token use OS secure storage; app lock does not encrypt workspace data.

See [architecture notes](docs/architecture.md).

## Support

Tworivo is intended to be free to use. Donations are completely optional.

[![Support the developer](https://img.shields.io/badge/Support%20the%20developer-monobank-171717?style=for-the-badge)](https://send.monobank.ua/jar/A2U3KDAYw)

[![Telegram projects](https://img.shields.io/badge/Telegram-Developer%20projects-229ED9?style=for-the-badge&logo=telegram&logoColor=white)](https://t.me/kkdslouprojects)

Follow the developer's [project channel](https://t.me/kkdslouprojects) for news and updates.

## License

A source-code license has not yet been selected. Public repository access does not itself grant redistribution rights.
