# ADR 0002 — Note identity is the native KDBX entry UUID

- **Status:** Accepted
- **Date:** 2026-01-01
- **Amends:** `docs/adr/0001-initial-adr.md` (note identity, storage backend, data model, links, vault open, MVP order)

## Context

ADR 0001 required each note to carry a KeeNote-specific `KeeNotes.ID` custom string field (UUIDv7) distinct from the native KDBX entry UUID, and required KeeNote to produce standards-compliant KDBX 4.x itself or through a verified implementation.

Two verified facts changed what is achievable without compromising data safety:

1. **keepassxc-cli 2.8.0 (current Homebrew release) cannot write custom fields.** `add --help-all` and `edit --help-all` expose only standard entry fields — Title (`-t`), username (`-u`), password (`-p`), URL (`--url`), Notes (`--notes`), tags. There is no attribute flag, so `KeeNotes.ID` cannot be written by the CLI.
2. **Native KDBX 4.x writing in Blood (route C) is parked.** The spike reached S1 only: FFI to libcrypto yields AES-256-CBC (matches the `openssl enc` vector `56cbe187babf7b5df62924d78a3a5099`, round-trips), and the KDBX 4 header/KDF facts were confirmed against `Notes.kdbx`. The Handler paused it, and no application code uses it.

The Handler chose route **B**: keepassxc-cli is the KDBX engine, and the note ID is the native KDBX entry UUID that every entry already has.

## Decision

1. **keepassxc-cli is the sole KDBX engine.** KeeNote does not parse, decrypt, or write the `.kdbx` format itself. The vault remains a standard KeePass KDBX 4.x database; its password, KDF parameters, and cipher are owned by the vault and the CLI.
2. **Note ID = the entry's native KDBX UUID.** Stored in the KDBX `<UUID>` element (16 bytes; keepassxc-cli creates random v4 UUIDs, e.g. `{2df7cfcb-4d9e-4f08-84f8-cd7b6fc32013}`), verified preserved across `edit --notes`. No `KeeNotes.ID` field and no app-specific fields at all.
3. **Field mapping:** Title = note title, Notes = Markdown body, parent KDBX group = folder. Created/modified timestamps and entry history stay the standard KDBX `Times`/`History` metadata maintained by the CLI.
4. **Reading** goes through `keepassxc-cli export -q <vault>` — decrypted XML on stdout, parsed with the Blood `xml` package — never `show`, whose line-oriented output is ambiguous against arbitrary note bodies. In the export XML an entry's UUID is the base64 encoding of its 16 bytes; KeeNote's canonical text form is lowercase hyphenated hex (`xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx`).
5. **Writing** goes through `keepassxc-cli edit --notes` / `--title`, `add`, and `rm`, addressed by entry title/path. `rm` moves an entry to `Recycle Bin/` rather than deleting it; listings exclude that group.
6. **Duplicate titles are ambiguous to the CLI.** keepassxc-cli refuses to create a second entry with an existing path (exit 1), so CLI-created vaults keep titles unique. If an externally edited vault contains duplicate titles, KeeNote refuses to write to that title and reports the conflict instead of guessing.
7. **Password** is passed on the CLI's stdin only — never argv, environment, status text, logs, or temp files.
8. **Atomic save:** copy the vault to a private (0600) temp file in the same directory, run the CLI against the copy, verify the copy opens, then fsync and rename over the vault. A failed step leaves the original vault untouched.
9. **Note links** become `keenotes://note/<entry-uuid>` — same scheme, now carrying the entry UUID. Links stay ID-based and survive renames.

## Amendments to ADR 0001

| ADR 0001 section | Change |
| --- | --- |
| Non-negotiable decisions, bullet 3 | `KeeNotes.ID` dropped; the note ID is the native KDBX entry UUID. |
| Data model → Note | `id` and `entry_uuid` collapse into one value: the native KDBX entry UUID. No ID-uniqueness validation or ID-reuse rules are needed; UUID uniqueness is a KDBX property. |
| Links and backlinks | `keenotes://note/<UUIDv7>` → `keenotes://note/<entry-uuid>`. The ID is random, not time-ordered UUIDv7. |
| Daily notes | Drop "assign a normal UUIDv7"; the entry's native UUID is the note ID. |
| Vault lifecycle → Open, step 4 | Identify notes by the native entry UUID. |
| MVP order, item 3 | "generate, persist, validate, and resolve UUIDv7 note IDs" → "read and resolve native KDBX entry UUIDs as note IDs". |
| Implementation boundaries 2 and 9 | KDBX standard compliance is delegated to keepassxc-cli; no in-app cryptography, no custom fields to document. |

Not amended: single source of truth, atomic persistence, external-change safety, no plaintext leakage, KeePassXC interoperability, minimal scope.

## Consequences

Accepted costs:

- **No app-specific metadata.** With no custom field there is nowhere to store KeeNote metadata beyond KDBX standard fields. Features that need it (e.g. a daily-note key) must derive it from standard fields or come back for an ADR change.
- **IDs are random, not sortable.** Note lists order by title or file order, never by creation time from the ID.
- **Every write is a full vault rewrite** by the CLI (full KDF + encryption). Acceptable for a local single-user vault; saves stay debounced per ADR 0001.
- **Runtime dependency on keepassxc-cli.** The CLI must be installed and available; its 2.8.0 behaviour is now part of KeeNote's tested contract.
- **Password per operation.** Each CLI call needs the master password on stdin; the password lives in memory only for the unlock session.

Preserved gains: KeePassXC can still open the vault; no custom cryptography in KeeNote; the entry UUID survives edits and renames; the route C spike remains parked evidence, unused by the app.

## Alternatives considered

- **A — keepassxc-cli + XML rebuild of the whole vault** (export → edit XML → import): keeps `KeeNotes.ID`, but `import` refuses an existing database, every save rewrites the whole vault from XML, and the rebuild loses entry history, attachments, recycle-bin state, and unknown fields — contradicting ADR 0001's interoperability boundary.
- **A′ — CLI for standard edits + a one-entry XML-built temp database merged in for new notes** (verified: `KeeNotes.ID` survives a `merge` and a later `edit --notes`): keeps `KeeNotes.ID`, but needs a merge per new note and does not help entries created directly by the CLI.
- **C — native KDBX 4.x writer in Blood over libcrypto FFI:** proven only to S1 (AES-256-CBC round-trip); still needs Salsa20, Argon2d, the HMAC block stream, and inner-XML work plus its own fidelity testing. Parked by the Handler; revisit only if keepassxc-cli becomes a blocker.

## References

- `docs/adr/0001-initial-adr.md`
- `docs/planning/0005-kdbx-vault/findings.md` — keepassxc-cli 2.8.0 limits, route B probes on `/tmp/kpxb`, native spike S1
- `keepassxc-cli` 2.8.0 (`/opt/homebrew/bin/keepassxc-cli`)
