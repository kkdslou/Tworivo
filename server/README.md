# Encrypted sync relay (protocol v2)

Cloudflare Worker + SQLite-backed Durable Object, one object per workspace. Bind WORKSPACES to class Workspace, apply new_sqlite_classes migration, and bind RATE_LIMIT (per-IP request limit) before public exposure. The relay accepts only AES-GCM envelopes; the workspace key is generated on the first device and passed only through the locally displayed pairing code. The key is never sent to the relay. Device metadata, request timing and access tokens (hashed at rest) are not end-to-end encrypted.

Client build: `--dart-define=TWORIVO_SYNC_URL=https://your-worker.workers.dev`. Check `/health`. Protocol v1 devices must pair again; local ideas are preserved, old sessions are not reused. Existing server workspaces are not automatically migrated. Revocation prevents future authenticated requests, but cannot erase downloaded copies or rotate the old workspace key; key rotation and recovery are future work.

Maximum envelope 650 KB, request body 750 KB, 20 devices, single-use five-minute invitations. In-app polling every 10 seconds and on network/resume/edit; no guarantee while Android is suspended or the app terminated. Free-tier quotas, backups, abuse controls and real-device integration must be verified before public release. Do not expose a paid plan or enable paid services without approval. Never log pairing codes or encryption keys.
