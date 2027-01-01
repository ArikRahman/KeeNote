# AGENTS.md — KeeNote

> **Amended by [ADR 0002](0002-note-identity.md).** Note identity is the native KDBX entry UUID; `KeeNotes.ID` is dropped and `keenotes://note/<UUIDv7>` becomes `keenotes://note/<entry-uuid>`. Statements below about `KeeNotes.ID`, UUIDv7 note IDs, or in-app KDBX engineering are superseded. Everything else stands.

## Mission

Build **KeeNote**, a local-first, cross-platform graphical Markdown notes application whose authoritative storage is a standard **KeePass KDBX 4.x** database. KeeNote is implemented **entirely in Blood**, including its GUI using Blood's GUI facilities. Do not substitute Rust, TypeScript, Tauri, Electron, or a web frontend. Prefer minimal dependencies and prioritize security, correctness, and interoperability over feature breadth.

## Non-negotiable decisions

- A KeeNote-created `.kdbx` vault is the source of truth. Do not use a plaintext note directory or SQLite as the primary store.
- The MVP focuses on **KeeNote-created vaults**, not arbitrary pre-existing password databases. Standard KeePassXC should be able to open the vault and read notes and attachments.
- Each note is a standard KDBX entry. Store its title in the standard Title field, Markdown body in Notes, and UUIDv7 in a custom field named `KeeNotes.ID`. Keep the native KDBX entry UUID distinct.
- Use KDBX groups as folders. Preserve their native stable UUIDs as group identities. Notes belong to a group through the standard KDBX hierarchy, not a redundant mutable folder path.
- Attachments belong to individual KDBX entries and should appear in an attachments panel, analogous to KeePassXC. Inline attachment URIs are a later feature.
- Use ID-based Markdown links in the form `keenotes://note/<UUIDv7>`. Derive backlinks by scanning links; never rely on titles as identity. Renaming a note must not rewrite or break existing ID links.
- Source-first, simple editor inspired by VS Code/Zed, with an uncluttered Obsidian-like GUI.
- Support template-based daily notes.
- Unlock with a master password initially. No built-in synchronization; users can sync the KDBX file externally (e.g. Syncthing).
- No persistent SQLite index for MVP. Any lookup/backlink index is disposable and in memory.
- Saving is available through Ctrl+S and an inactivity save timeout, and is attempted on vault close. Entry history should be recorded on meaningful persisted saves, not every keystroke.
- Support a configurable inactivity **auto-lock** timeout distinct from the save timeout. Locking clears decrypted notes, keys, editor buffers, indexes, and other sensitive state to the extent supported by Blood and the OS.
- If the on-disk vault changes externally, warn and offer cancel, reload, or backup-current-state-then-reload. Never silently overwrite external changes.
- Prefer lazy construction of editor buffers, note views, and indexes; do **not** claim KDBX can decrypt individual entries independently without first opening/decrypting its database payload.

## Implementation boundaries

1. **Blood-only application code.** Use Blood's GUI system. Do not introduce another application language or runtime. Before using a Blood API or package, inspect the installed compiler, documentation, and actual supported interfaces; do not invent APIs.
2. **Standards-compliant KDBX.** Use a verified, interoperable implementation of KDBX 4.x and its supported cryptographic primitives. Never design custom cryptography. If safe KDBX or crypto functionality is unavailable in Blood, document the blocker and isolate it behind an interface rather than silently replacing the stack or implementing unaudited primitives.
3. **Single source of truth.** Changes in memory are pending until the KDBX vault is safely persisted. Derived indexes can always be rebuilt.
4. **Atomic persistence.** Serialize and encrypt to a safe temporary destination, validate the result, then replace the vault atomically where supported. Keep a recoverable backup strategy. Do not truncate the only good copy before a successful save.
5. **External-change safety.** Record the vault's on-disk identity/version when opened and compare before writing. File timestamps alone may be insufficient; use a robust fingerprint where practical. Never merge or overwrite conflicting state silently.
6. **No plaintext leakage.** Do not log passwords, keys, decrypted Markdown, attachment content, or sensitive metadata. Avoid plaintext disk caches, crash dumps, temporary files, and persistent search indexes. Document platform limitations of memory clearing honestly.
7. **Interoperability.** Do not corrupt or strip unknown standard KDBX fields, history, attachments, or group metadata when round-tripping a vault. Test saved files in KeePassXC.
8. **Minimal scope.** Defer SQLite, graphs, rich WYSIWYG, inline attachments, custom sync, and full Org-mode task/property features until the MVP is stable.
9. **Use keepassxc-cli** Use separation of concerns and reduce redunandacy by using this nifty tool.

## Data model

### Note

- `id`: UUIDv7, persisted as `KeeNotes.ID` custom string field.
- `entry_uuid`: native KDBX entry UUID, preserved on edits.
- `title`: standard KDBX Title field.
- `markdown`: standard KDBX Notes field; preserve user-authored source as faithfully as possible.
- `group_uuid`: native KDBX parent group identity.
- `attachments`: standard per-entry KDBX binary attachments.
- `created_at`, `modified_at`, `history`: standard KDBX metadata and entry history.

Validate that `KeeNotes.ID` values are unique within the vault. Treat missing or duplicate IDs as recoverable validation issues, not an excuse to silently rewrite identities. Never reuse an ID for a new note after deletion within the application's known state.

### Links and backlinks

Canonical note link example:

```markdown
[Engineering Design](keenotes://note/019b7c40-8f62-7b21-a47d-cf59e2c48a31)
```

Resolve the UUIDv7 target regardless of the display label. Index outgoing links in memory and derive incoming backlinks. Show broken links without guessing a target. A rename does not change the ID or existing display labels. Avoid parsing apparent links inside fenced code blocks as actual references.

### Daily notes

Create daily notes from a configurable Markdown template. Assign a normal UUIDv7 and store them as normal KDBX entries. Use a deterministic date marker or lookup rule to avoid accidental duplicate daily notes for the same date; keep the exact metadata representation simple and documented.

## Vault lifecycle

### Open

1. Select a KeeNote-created `.kdbx` file.
2. Prompt for master password; do not persist it in plaintext.
3. Validate and decrypt the vault.
4. Identify notes using `KeeNotes.ID`; read the KDBX group hierarchy.
5. Build only the minimal in-memory lookup/index state needed for navigation and backlinks.
6. Load individual note editor views on demand where practical.

### Edit and save

- Keep edits in memory until Ctrl+S, inactivity save timeout, or close.
- Distinguish dirty editor state from successfully persisted vault state.
- Debounce saves; do not rewrite the vault for each keystroke.
- Record a KDBX history revision for a meaningful saved change, with a reasonable retention policy to prevent unbounded vault growth.
- Never mark data clean before a successful durable write.
- If save fails, retain unsaved state and present a clear recovery path.

### External modification

If the disk file changed since open or last successful save, block automatic overwrite and offer:

1. **Cancel** and preserve the in-memory session.
2. **Reload** from disk, with explicit warning if local changes would be lost.
3. **Backup current state, then reload**, ensuring backup success before discarding local changes.

No automatic KDBX merge is required for MVP.

### Lock and close

- Auto-lock timeout is configurable and separate from the save timeout.
- Before auto-lock or close, attempt to persist dirty changes.
- If persistence fails, do not destroy the only recoverable copy of unsaved work; notify the user and offer a safe resolution.
- On successful lock, release and clear sensitive decrypted state as far as technically possible. On next unlock, rebuild indexes and editor state from the vault.

## MVP order

1. **KDBX vault foundation:** create, unlock, read, safely write, and reopen a KeeNote-created KDBX 4.x vault; verify KeePassXC interoperability.
2. **Markdown CRUD:** create, edit, delete, and browse notes and KDBX groups in a simple Blood GUI.
3. **Stable IDs:** generate, persist, validate, and resolve UUIDv7 note IDs.
4. **ID links and backlinks:** parse canonical links, navigate targets, and display incoming links.
5. **Daily notes:** create/open a daily note from a template without unintended duplicates.
6. **Safety hardening:** save timeout, entry history, auto-lock, attachments panel, external-change detection, backups, and failure recovery.

## Testing requirements

- Round-trip vault creation and reopening; verify Markdown byte/content preservation where expected.
- Open a KeeNote-created vault in KeePassXC and inspect title, Notes field, custom ID, group, and attachment.
- Verify IDs survive rename, move, save, reopen, and history revisions.
- Verify backlink results update after edits and remain valid after renames.
- Verify duplicate IDs and missing targets are handled safely.
- Simulate interrupted saves, incorrect passwords, corrupted vaults, and external modification during dirty edits.
- Verify save-timeout and auto-lock-timeout behavior independently.
- Verify no plaintext notes, passwords, or keys are written to logs or ordinary cache files.
- Test across available target platforms without assuming all platforms have identical atomic-write or secure-memory behavior.

## Working rules for coding agents

- Implement small vertical slices that compile and run with the actual Blood toolchain.
- Inspect repository conventions and compiler/tool versions before writing code.
- Prefer explicit invariants, tests, and error handling to speculative abstractions.
- Keep the vault format standard and document every KeeNote-specific custom field.
- Do not introduce SQLite or an additional language without a new explicit project decision.
- Do not silently weaken encryption, persistence guarantees, or KeePassXC compatibility to make a feature work.
- When a requirement conflicts with technical constraints, explain the tradeoff and preserve data safety first.

## Deferred / not decided

- SQLite stored as an encrypted KDBX attachment or other indexing approach.
- Rich Markdown preview, inline attachment URIs, graphs, and WYSIWYG editing.
- Full Org-mode functionality beyond persistent note IDs.
- Advanced hardware-key or OS-keychain unlock.
- Built-in sync and automatic multi-writer merging.

The goal is a **small, reliable, Blood-native KeePass-compatible Markdown notebook**, not a broad plugin platform.
