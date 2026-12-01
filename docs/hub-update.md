# Workspace Hub preview 0.16.0

Dashboard contains six configurable in-app widgets. Focus, Ctrl+K on the main page, split views, status statistics, latest-edit timeline and custom text fields are first implementations. Local note spaces are separate from personal device sync and do not offer the entire project toolset. The theme/template store is a starter catalog with user JSON import/export, not a public marketplace. Widgets are inside the app, not Windows desktop widgets.

Updater downloads the official release EXE, checks SHA-256 from GitHub metadata, flushes saves and launches the installer after confirmation. Preview installers are unsigned. No silent installation or signature verification. Missing digests prevent in-app installation.

Shared project documents use separate v3 objects, individual tokens, AES-GCM payloads, revision checks, and server-enforced owner/editor/viewer roles. Owners invite and revoke. Personal records are never automatically shared. Explicit save and refresh, no offline collaboration or live collaborative Kanban. Cloudflare accepted the updated Worker. Fifteen authorization and isolation cases passed a mocked Durable Object harness; live client integration testing remains pending. Revocation cannot erase previously downloaded copies. Share invitation codes only with known collaborators.

No performance benchmarks or full runtime validation yet.
