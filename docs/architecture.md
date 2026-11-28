# Architecture

## Local foundation

The UI uses a WorkspaceStore backed by an injectable snapshot repository. Projects and folders are represented as collections with an optional parent ID (folders belong to a project). Ideas reference a collection ID or belong to Inbox. UUIDs and UTC timestamps prepare records for future synchronization.

The current JSON snapshot is stored locally with shared_preferences; it is not encrypted and is a prototype, not a durable database for critical data. Do not use it as the only copy of important ideas. When paired, the sync service makes authenticated requests to the explicitly configured server.

## Sync design (prototype, not deployed)

The first implementation uses whole workspace snapshots and persists the last acknowledged snapshot alongside local records. Three-way merge retains separate edits and conflict copies, and propagates a deletion when the peer is unchanged. Compare-and-swap revisions prevent blind overwrites. Devices poll while the app runs, and retry on network changes, edits and resume. The relay stores per-device token hashes and expiring single-use pairing invitations in a SQLite-backed Durable Object. Migrate local state to transactional SQLite and per-record outbox before production. Add E2EE, account recovery, quota/abuse controls, and backup policy before public launch. See server/README.md.

## Share design

The initial implementation copies Markdown or plain text locally. Users manually paste into AI assistants. Future file export and native share sheet should preview the exact content and allow exclusion of sensitive material. Private links will require scoped permissions, expiry and revocation; public links must be explicit opt-in.

## Release discipline

No build workflows until explicitly enabled. Generate and review platform runner files before testing on each OS. No code signing or installer is present yet.
