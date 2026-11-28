# Architecture

## Local foundation

The UI uses a WorkspaceStore backed by an injectable snapshot repository. Projects and folders are represented as collections with an optional parent ID (folders belong to a project). Ideas reference a collection ID or belong to Inbox. UUIDs and UTC timestamps prepare records for future synchronization.

The current JSON snapshot is stored locally with shared_preferences; it is not encrypted and is a prototype, not a durable database for critical data. Do not use it as the only copy of important ideas. No automatic network requests are made.

## Sync design (planned, not deployed)

Migrate local state to SQLite with transactional writes and a durable outbox. Maintain a server revision per record, user ownership, client-generated UUIDs, tombstones for deletions, and explicit conflict copies when two devices edit the same record. Use a cursor to retrieve changes incrementally. Authenticate each request and authorize each record on the server; do not trust a client-supplied owner ID. Store tokens in platform secure storage and enforce HTTPS. Consider Cloudflare Workers and D1 or PostgreSQL behind a replaceable API adapter.

## Share design

The initial implementation copies Markdown or plain text locally. Users manually paste into AI assistants. Future file export and native share sheet should preview the exact content and allow exclusion of sensitive material. Private links will require scoped permissions, expiry and revocation; public links must be explicit opt-in.

## Release discipline

No build workflows until explicitly enabled. Generate and review platform runner files before testing on each OS. No code signing or installer is present yet.
