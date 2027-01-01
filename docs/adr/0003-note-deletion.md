# ADR 0003 — Deleting a note moves it to the KeePassXC Recycle Bin

- **Status:** Accepted
- **Date:** 2026-01-01
- **Builds on:** `docs/adr/0002-note-identity.md` (keepassxc-cli as the KDBX engine, entries addressed by title/path, listing excludes the Recycle Bin)

## Context

The MVP requires deleting notes (ADR 0001). Under route B (ADR 0002), `keepassxc-cli rm <vault> <title>` is the delete primitive, and the Handler confirmed these behaviours on keepassxc-cli 2.8.0 before the decision:

1. **`rm` is a soft delete.** It exits 0 and moves the entry into the vault's `Recycle Bin/` group (`Successfully recycled entry <title>.` without `-q`). The entry can be restored or permanently removed in KeePassXC.
2. **The Recycle Bin is already invisible to KeeNote.** `parse_export` skips entries inside the Recycle Bin group (matched by `RecycleBinUUID` or the name `Recycle Bin`) and inside `<History>`. A recycled note disappears from the VAULT list on the next re-export.
3. **A recycled entry keeps its title.** After recycling `Alpha`, `add Alpha` exits 1 with `Could not create entry with path Alpha.` until the entry is purged (`rm "Recycle Bin/Alpha"`, which exits 0). The raw CLI error does not explain why an apparently unused title is refused.
4. **`edit --title` does not check duplicates.** Renaming an entry onto a live or recycled title succeeds and produces duplicate titles in the vault; `rm <title>` then removes one entry. This is a pre-existing keepassxc-cli 2.8.0 limitation, not introduced here.

The Handler was grilled on four decisions and chose the recommended option for each: soft delete to the Recycle Bin, a per-row trash button plus a confirm dialog, clearing the editor when the active note is deleted, and vault-only scope. The Handler also asked for this ADR.

## Decision

1. **Delete is a soft delete to KeePassXC's Recycle Bin.** `vault_delete(v: VaultRef, title)` reuses the ADR 0002 write recipe: fingerprint check (`Vault changed on disk; delete refused`), 0600 sibling temp copy, `keepassxc-cli rm -q <temp> <title>`, atomic `replace_file_bytes_with_mode(.Synced, 0o600)` over the vault, temp unlink, then re-export via `vault_open`. The original vault is never handed to the CLI; a failed delete leaves the vault byte-identical.
2. **KeeNote never permanently deletes or restores vault entries.** Restore and purge stay in KeePassXC. The Recycle Bin is the undo.
3. **Delete UI is a trash `icon_button` on each VAULT row** opening a `ui.kit.dialog` titled `Delete note`: `Move "<title>" to the KeePassXC Recycle Bin? You can restore it in KeePassXC.` with Cancel and a Danger Delete button. When the target is the active note with `status == "Unsaved changes"`, the dialog adds `Unsaved changes in this note will be discarded.` Cancel closes the dialog and changes nothing (`State.pending_delete = ""`).
4. **Deleting the active note clears the editor.** The document is emptied via `replace_text(s, "")`, `active_title` and `title_input` are cleared, and status becomes `Deleted <title>`. Unsaved edits in that note are discarded after the confirm. Deleting any other note leaves the editor text untouched.
5. **Scope is vault notes only.** FILES (`.md` / `.markdown` in the working directory) stays read-only; no delete action is added for plain files.
6. **Recycled-title collisions get a clear reason.** When `vault_add` fails with `Could not create entry`, KeeNote re-exports and checks whether the title exists only in the Recycle Bin; if so it reports `Title is in Recycle Bin; remove it in KeePassXC or pick another title` instead of the raw CLI error. Live duplicate titles keep the CLI message.
7. **Status and failures:** success reports `Deleted <title>` (green dot); failure reports `Delete failed: <reason>` (red dot) and keeps the notes list as it was.

## Consequences

Accepted costs:

- **No undo inside KeeNote.** The note is gone from the VAULT list immediately; restoring it requires opening KeePassXC and moving the entry out of the Recycle Bin.
- **Recycled titles stay occupied.** A new note cannot take a deleted note's title until the trashed entry is purged in KeePassXC; KeeNote explains this on the add error path.
- **Duplicate titles remain possible via rename.** `keepassxc-cli edit --title` does not reject duplicates; KeeNote does not add its own uniqueness check in this slice. `rm <title>` on a duplicated title removes one matching entry.
- **Every delete is a full vault rewrite** (KDF + encryption by the CLI on the temp copy), like save and add. Acceptable for a local single-user vault.

Preserved gains: the vault stays a standard KDBX 4.x file KeePassXC can open; the original vault is never modified by the CLI directly; the fingerprint guard blocks deletes against an externally changed vault; no new dependencies.

## Alternatives considered

- **Permanent delete** (`rm` the entry, then `rm "Recycle Bin/<title>"` to purge): frees the title immediately, but is irreversible even in KeePassXC and gives up the safest default. Rejected for the MVP.
- **Row trash with no confirmation**: fewer clicks, but misclicks on compact rows delete notes; relies entirely on the user knowing about KeePassXC's Recycle Bin. Rejected.
- **Refuse to delete the active note while it has unsaved changes**: honest, but KeeNote has no discard button yet, so it would force a Save before Delete. Rejected in favour of the confirm dialog warning and clearing the editor.
- **Delete `.md` files too**: different persistence model (unlink on disk, no Recycle Bin) and outside ADR 0002's vault source of truth. Rejected for the MVP.

## References

- `docs/adr/0002-note-identity.md` — keepassxc-cli engine, atomic write recipe, Recycle Bin exclusion
- `docs/planning/0006-delete-note/findings.md` — keepassxc-cli 2.8.0 `rm` probes and Handler decisions
- `vault.blood` — `vault_delete`, `write_through_cli`, `recycle_conflict_reason`, `parse_entries`
- `main.blood` — `Msg.DeleteNote` / `CancelDelete` / `ConfirmDelete`, `State.pending_delete`, `delete_vault_note`, VAULT row trash button and delete dialog
