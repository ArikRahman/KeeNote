# KeeNote

KeeNote is a 100% Blood desktop Markdown editor for notes stored in a KeePass KDBX 4.x vault. One window: unlock the vault with its master password, pick a note in the sidebar, edit its Markdown, save it back into the vault as a standard KDBX entry (Title + Notes, identified by the native entry UUID — ADR 0002).

Storage goes through `keepassxc-cli` (route B in `docs/planning/0005-kdbx-vault/`); KeeNote never implements KDBX crypto or parsing. The longer architecture — `keenotes://` links and backlinks, daily notes, entry history, sync — is in `docs/adr/0001-initial-adr.md` as amended by `docs/adr/0002-note-identity.md`; note deletion is in `docs/adr/0003-note-deletion.md`.

## Run

```sh
just run     # build and open the KeeNote window
just --list  # every task: check, test, lint, fix, build, release, ci, ...
```

Needs the Blood toolchain (`blood`, 0.0.30), `just` (recipes run under nushell) and `keepassxc-cli` on PATH (Homebrew cask `keepassxc`, 2.8.0; KeeNote also checks `/opt/homebrew/bin`, `/usr/local/bin`, `/usr/bin`). Run `just check` and `just test` after edits.

## What works today

- **Unlock** — the window opens on an Unlock card: vault path (default `Notes.kdbx`) and master password. A wrong password leaves the vault locked and reports `Unlock failed: ...`.
- **Vault notes** — the sidebar's VAULT section lists the vault's entries (Title), excluding the Recycle Bin and entry history; the count badge shows how many. Clicking one loads its Notes field into the editor and reports `Opened <title>`.
- **Save** — Save or Cmd+S writes the document text to the active vault note's Notes field. The title field above the editor renames the entry. Both go through `keepassxc-cli edit` on a private (0600) sibling copy of the vault, which then replaces the vault atomically and durably; a refused edit leaves the vault file byte-identical and reports `Save failed: ...`.
- **New note** — the `+` button in the VAULT header creates a new entry from the current document text with a unique title (`Untitled`, `Untitled 2`, ...) and selects it. Its note ID is the entry UUID read back from the vault.
- **Delete note** — each VAULT row has a trash button; it opens a confirm dialog (`Delete note`) with Cancel and Delete. Delete runs `keepassxc-cli rm` on a 0600 temp copy and atomically replaces the vault, moving the entry to KeePassXC's Recycle Bin so the note disappears from the list but stays recoverable in KeePassXC. Deleting the active note clears the editor and selection (`Deleted <title>`); other notes keep the editor text.
- **External-change guard** — the vault's SHA-256 fingerprint is recorded at unlock; a save or delete is refused when the file changed on disk since.
- **Markdown files** — the sidebar's FILES section still lists `.md` / `.markdown` files in the working directory; clicking one loads it into the editor and Save writes it back as plain text.

Not built yet: `keenotes://` links and backlinks, daily notes, attachments, entry history UI, Recycle Bin restore/purge from the app, auto-lock, save timeout, sync.

## Limitations (keepassxc-cli 2.8.0)

- **Masked password field** — `ui` has no masked input, so the field displays one `*` per character and edits are mapped back onto the real password; **Show** toggles plain view. The password is never logged, never in argv/status, and kept in memory only.
- **Cannot clear a note body to empty** — `keepassxc-cli edit --notes ""` is treated as "not provided" ("Not changing any field", exit 1). KeeNote refuses to clear a non-empty body and reports it; notes created empty (and renames of empty notes) work.
- **Titles are entry paths** — `keepassxc-cli` addresses entries by title, so `add` refuses a duplicate title and KeeNote reports `Save failed: ...`. `edit --title` does not reject duplicates (see below).
- **`keepassxc-cli` is a runtime dependency** — the vault is exported/edited by the CLI on every unlock and save; the CLI must be installed.
- **Recycle Bin** — `rm` in the CLI moves entries to the Recycle Bin group; KeeNote excludes that group from the list and never purges it. Restore or permanently remove trashed notes in KeePassXC. A recycled entry keeps its title, so adding a note with that title reports `Title is in Recycle Bin; remove it in KeePassXC or pick another title` until it is purged.
- **Duplicate titles via rename** — `keepassxc-cli edit --title` does not reject an existing title, so renaming a note onto another note's title can create duplicates; `rm` then removes one matching entry. KeeNote does not add its own uniqueness check for renames yet.

## Map

| File | Use it for |
| --- | --- |
| `main.blood` | The app: `Msg`, `State`, `draw` (unlock card + editor + delete dialog), sidebar, note open/save/new/delete, `main`, and the UI-level tests. |
| `vault.blood` | The KDBX slice: `VaultNote`, `VaultRef`, `VaultResult`, `vault_open`, `vault_save`, `vault_add`, `vault_delete`, `parse_export` (export XML → notes), `run_cli` (keepassxc-cli with stdin password), atomic temp-copy writes, fingerprint. |
| `docs/adr/0001-initial-adr.md` | Architecture, non-negotiables, data model, vault lifecycle, MVP order (amended by ADR 0002). |
| `docs/adr/0002-note-identity.md` | Note identity = native KDBX entry UUID; keepassxc-cli as the KDBX engine; read/write recipes. |
| `docs/adr/0003-note-deletion.md` | Deleting a note moves it to the KeePassXC Recycle Bin (soft delete, confirm dialog, active-note reset, vault-only scope). |
| `docs/GLOSSARY.md` | Exact terms for the project, the Blood toolchain, the vault slice and the editor. |
| `AGENTS.md` | Blood package rules for this repo. |
| `justfile` | Task recipes; see `just --list`. |
| `package.blood`, `package.lock` | Manifest and dependency pins: `ui`, `ui.app`, `ui.doc`, `ui.authority`, `xml`; package-level `ffi: Ffi {}` for `std.os.Libc` (atomic vault replace, temp unlink). |
