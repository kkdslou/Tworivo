# Tworivo 0.7 architecture

- V0.3: SQLite snapshot transactions; AES-256-GCM encrypted local payload with OS-keychain key; migration from preferences. Encrypted v2 sync relay and locally exchanged workspace key. No data loss should be assumed without testing; the app password is a UI gate, not a separate encryption key.
- V0.4: Markdown editor, preview, tags, pinned ideas, images (180 KB limit), manual trash restore/purge, templates and 10 local editing versions per idea (included in sync). No automatic 30-day purge yet.
- V0.5: export TXT/MD/JSON, import TXT/MD/JSON, plaintext JSON backup, native share API and copy/open ChatGPT/Claude/Gemini; no automatic submission or private web links.
- V0.6: local themes, accents, glass opacity/blur, backgrounds and partial EN/UK/PL translations.
- V0.7: desktop tray, optional close-to-tray, Ctrl+Shift+N quick editor, lock and sync actions. Linux desktop environment support varies; Android background execution is OS-limited.

All are source implementations pending Flutter/native validation. V0.7.1 uploaded the v2 Worker and enabled its public subdomain. Public HTTP health and integration are unverified. The server requires two rate-limit bindings and throttles presence writes. The sync protocol uses encrypted whole snapshots (650 KB beta limit), three-way merge, revision CAS and authenticated per-device tokens. Pairing code contains a high-entropy key; do not disclose it publicly. Key rotation, recovery, public share links, validation of native QR scanning, production abuse controls, full localization, automated backups and Android background scheduling remain pending. Backups and exports are plaintext, by design, and must be kept private.

No CI workflows; no release executables. Native setup: see server/README.md and docs/platforms.md.
