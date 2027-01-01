# Glossary

Terms used in this repo. Architecture terms come from `docs/adr/0001-initial-adr.md`; editor terms from `main.blood`.

## Project

- **KeeNote** — the intended app: local-first, cross-platform Markdown notes stored in a KeePass KDBX 4.x vault, written 100% in Blood.
- **keenote** — the Blood package name (`package.blood`, entry `keenote.main`), the namespace in `main.blood`, and the built executable `./keenote` in the repo root (Mach-O arm64, gitignored, produced by `blood build`). The window title is **KeeNote**.
- **vault** — a KDBX 4.x file. Unlock with a master password, decrypt, then edit; every change is pending until the vault is saved.
- **KDBX** — KeePass database format. The only authoritative store; standard KeePassXC must open what KeeNote writes. KeeNote reaches it through `keepassxc-cli` only (ADR 0002).
- **note ID** — the native KDBX entry UUID (16 bytes, shown as lowercase hyphenated hex), per ADR 0002. `KeeNotes.ID` (the old UUIDv7 custom field) is dropped: `keepassxc-cli` cannot write custom fields.
- **UUIDv7** — time-ordered UUID; no longer used for note identity (ADR 0002), kept here for the superseded ADR 0001 text.
- **keenotes:// link** — ID-based Markdown link in the form `keenotes://note/<entry-uuid>` per ADR 0002 (deferred; not implemented).
- **backlinks** — notes that link to a given note, derived by scanning `keenotes://` references. Never stored; `keenotes://` inside fenced code blocks does not count.
- **daily notes** — notes created from a Markdown template, found by a deterministic date rule so a date never gets duplicates.
- **in-memory index** — disposable lookup/backlink index; SQLite is deferred.
- **inactivity save timeout** — persist pending changes after idle time. Separate from **auto-lock**, which saves, locks and clears decrypted data from memory.
- **Syncthing** — the expected external sync mechanism; KeeNote has none built in. On an external edit of an open vault, offer Cancel, Reload, or Back up then reload; never silently overwrite.
- **MVP** — per `docs/adr/0001-initial-adr.md`: KDBX encryption + KeePassXC interop, create/edit/delete Markdown notes, UUIDv7 identities, ID links + backlinks, template daily notes.

## Repo and Blood toolchain

- **Blood** — the language (toolchain 0.0.30; deps pinned at `ui` v0.0.30). One package per file; entry files declare `namespace keenote`.
- **package.blood** — manifest: name `keenote`, version `0.1.0`, entry `keenote.main`, deps `ui`, `ui.app`, `ui.doc`, `ui.authority`, `xml`; package-level `ffi: Ffi {}` (no symbol list) for `std.os.Libc`. `ui` carries `allow_ffi` and the `blood_ui_live_relayout_cb` callback grant.
- **package.lock** — resolved dependency pin.
- **main.blood** — the app: `Msg`, `State`, `draw`, `shell`, `save_text`, `open_note`, note open/save/new/delete helpers, `main`, UI tests.
- **vault.blood** — the KDBX slice: `VaultNote`, `VaultRef`, `VaultResult`, `vault_open`, `vault_save`, `vault_add`, `vault_delete`, `parse_export`, `run_cli`, `write_through_cli`, `sha256_hex`, `uuid_from_b64`, and their tests.
- **note.md** — default `.md` path in `State.path`; replaced with the editor's committed text on each Save of a plain file. The repo-root copy is sample output, untracked.

## Editor (current MVP)

- **SharedDocument** (`ui.SharedDocument`) — the single editable text buffer: text, revision, undo/redo. Created with `new(id, text, HistoryLimit, cap)`. Not `Storable`, so it lives in `State` directly.
- **pane** (`ui.authority.Owner`) — mount handle from `doc.mount(key, window)`; `v.editor(...)` takes the document and its pane together.
- **EditorChange** — edit message from the editor: document owner, target, and a `FieldChange { operation, selection, text, basis }`.
- **basis** — the document revision an edit was made against. `apply_change` rejects a stale basis; the view refetches.
- **EditorSpec** — editor layout config `{ w, h, font, style }`; the MVP passes `{ h: .Fill }`.
- **Msg** — app message enum: `Edited(EditorChange)`, `Path(str)`, `Save`, `ToggleSidebar`, `Open(str)`, `VaultPath(str)`, `Password(str)`, `Unlock`, `OpenVaultNote(str)`, `Title(str)`, `NewNote`, `TogglePassword`, `DeleteNote(str)`, `CancelDelete`, `ConfirmDelete`.
- **State** — `{ doc, pane, path, status, sidebar_open, files, vault_path, password, show_password, vault_open, fingerprint, notes, active_title, title_input, pending_delete }`. Satisfies `std.Storable`, so it can be passed to `ui.app.Runner.next`. `password` stays in memory only and is cleared only on close (no lock UI yet). `pending_delete` is the title awaiting delete confirmation (`""` = dialog closed).
- **shell** — `fn shell(_s, mut sh: ui.app.Shell<ui.app.Main, Msg>)`: declares the 980×660 window and the traffic-light inset each turn.
- **count_words** — counts whitespace-separated words in the document text (newlines/tabs normalized to spaces, split on `" "`).
- **status_color** — footer dot color: green for `Saved to` / `Deleted`, amber for `Unsaved changes` / `Enter a file path`, red for `Save failed` / `Open failed` / `Delete failed`, subtle otherwise.
- **status** — one-line state: `Locked`, `Unlocked N notes`, `Unlock failed: <reason>`, `Not saved`, `Unsaved changes`, `Saved to <path>`, `Saved to vault: <title>`, `Save failed: <reason>`, `Deleted <title>`, `Delete failed: <reason>`, `Enter a file path`, `Opened <path>`, or `Open failed: <path>`.
- **header** — 52 pt top row that doubles as the custom titlebar: `KeeNote` title, vault path label, `⌘S` chip, Save button, and sidebar toggle (SF Symbol `sidebar.left`). Left padding `HEADER_INSET` (82 pt) clears the traffic lights. Shown only when the vault is unlocked.
- **traffic-light inset** — `Shell.traffic_light_inset(ui.TrafficLightInset { start: 18.0, top: 18.0 })` set in `shell`; centers the three macOS window buttons in the header so they no longer overlap the app UI. Requires the `ui.app.Runner.next` loop instead of `ui.app.run`.
- **footer** — 34 pt bottom status bar: colored dot from `status_color` plus the status line on the left, `N words · M lines` (from `count_words` and `doc.line_count()`) on the right.
- **sidebar** — collapsible 232 pt left panel, closed by default; toggled by the header's sidebar icon button. Two sections: **VAULT** (note titles from `State.notes`, count badge, `+` new-note button, active note accent-tinted; each row has a clickable label row plus a `trash` `icon_button` sending `Msg.DeleteNote(title)`) and **FILES** (`.md`/`.markdown` files in the working directory, count badge; read-only list). Both use `v.scroll` with clickable `v.row` items (`v.on_click`).
- **files** — `Vec<str>` of `.md` sidebar entries from `list_notes` (`std.sys.Fs.list`, sorted). Refreshed when the sidebar opens and after Save.
- **list_notes** — `fn list_notes(dir) -> Vec<str> needs { std.sys.Fs }`: `.File` entries whose name ends with `.md`/`.markdown`, sorted.
- **open_note** — reads the file and replaces the document text through `apply_change` (`.Paste` full-span when non-empty, `.Cut` when empty); updates `path` and `status`; missing/unreadable files leave the document untouched.
- **replace_text** — helper doing the full-span `apply_change` (`Paste` or `Cut`) on the mounted pane.
- **save_text** — writes `doc.text()` to `s.path` with `std.sys.write_text`; needs `std.sys.Fs`; refuses an empty path.
- **contracts** — Blood `requires`/`ensures` clauses: `open_note` requires a non-empty path (`requires path.len() > 0u64`), `count_words` ensures `r <= text.len()`. Runtime-checked as a `blood trap` with blame (caller for `requires`, callee for `ensures`). `blood check` does not fold `str` comparisons, so both are runtime-only; numeric constant violations (e.g. `half(0)`) are refused statically with `contract_violation_static`.
- **MemFs** — fake filesystem the `.md` save/list/open tests run under (`provide { std.sys.MemFs }`).
- **unlock card** — full-window centred column shown while `State.vault_open` is false: vault path field (`Msg.VaultPath`), password field (`Msg.Password`; shows `mask_secret(password)` unless `State.show_password`, edits mapped by `unmask_edit`; Show/Hide button sends `Msg.TogglePassword`), Unlock button (`Msg.Unlock`), status line.
- **active_title / title_input** — `active_title` is the vault entry title currently loaded in the editor (`""` = editing a plain `.md` file); `title_input` is the editable title field above the editor (`Msg.Title`). Saving passes `old=new` to `keepassxc-cli edit --title` only when they differ.
- **open_vault_note** — finds the note by title in `State.notes`, replaces the document text, sets `active_title`/`title_input`, reports `Opened <title>`.
- **unlock_vault** — calls `vault_open(vault_path, password)`; on success stores notes + fingerprint and reports `Unlocked N notes`; failure keeps the vault locked with `Unlock failed: <reason>`.
- **save_vault_note** — saves the active vault note through `vault_save`; guards: empty title refused, clearing a non-empty body refused (keepassxc-cli 2.8.0 ignores `--notes ""`), unchanged empty note is a no-op `Saved to vault: <title>`.
- **create_note** — creates a new entry from the current document text via `vault_add` with a unique `Untitled`/`Untitled N` title (`unique_untitled`) and selects it.
- **delete_vault_note** — calls `vault_delete` for `title`, clears `pending_delete`; on success refreshes notes/fingerprint, clears the editor and selection when the deleted note was active (`replace_text(s, "")`, `active_title`/`title_input` empty), and reports `Deleted <title>`; on failure reports `Delete failed: <reason>`.
- **delete dialog** — `ui.kit.dialog` titled `Delete note` shown when `State.pending_delete` is non-empty: explains the move to KeePassXC's Recycle Bin, warns when the active note has `Unsaved changes`, and has Cancel (`Msg.CancelDelete`) and Danger Delete (`Msg.ConfirmDelete`). Scrim click/Escape also cancel.
- **stored_notes** — looks up a note's stored body by title in `State.notes`.

## Vault slice (route B, `vault.blood`)

- **VaultNote** — `{ id, title, notes, group }`: `id` is the entry UUID as lowercase hyphenated hex; `notes` is the Markdown body (KDBX Notes field); `group` is the group path (e.g. `Passwords`).
- **VaultRef** — `{ path, password, fingerprint }` passed to `vault_save`/`vault_add`/`vault_delete`; keeps the password out of argv/status.
- **VaultResult** — `{ ok, reason, notes, fingerprint, note_id }`: refreshed notes and fingerprint on success, human-readable `reason` on failure (`note_id` is set by `vault_add`).
- **fingerprint** — SHA-256 hex (`sha256_hex`) of the vault file bytes recorded at unlock; `vault_save`/`vault_add`/`vault_delete` refuse when it no longer matches (`Vault changed on disk; save refused` / `delete refused`).
- **parse_export** — `parse_entries` filtered to visible notes: `xml.Scanner` over `keepassxc-cli export -q` output tracks group depth, captures entry `<UUID>` (base64 → hex via `uuid_from_b64`), `Title`/`Notes` `<String>` values (XML entities decoded with `xml.decode`), marks entries inside the Recycle Bin group (matched by `RecycleBinUUID` or the name `Recycle Bin`) as `recycled`, skips `<History>` entries; `parse_export` returns only non-recycled notes, `.None` on malformed XML.
- **recycle_conflict_reason** — when `vault_add` fails with `Could not create entry`, re-exports the vault and reports `Title is in Recycle Bin; remove it in KeePassXC or pick another title` if the title exists only in the Recycle Bin.
- **run_cli / run_cli_stdin** — runs `keepassxc-cli` (`cli_program` checks `/opt/homebrew/bin`, `/usr/local/bin`, `/usr/bin`, else bare name) via `std.sys.spawn_stdin`, writing the password (or the script) to stdin; returns `CliResult { ok, code, stdout, stderr }`. The password never appears in argv, paths or the result.
- **vault_open** — reads bytes → fingerprint → `export -q` → `parse_export`; wrong password yields `Unlock failed: ...`.
- **write_through_cli** — writes the vault bytes to a sibling temp `${path}.tmp-<wall_ns>` (created 0600 by `Fs.write`), runs a `keepassxc-cli` subcommand (`edit`, `rm`, ...) on the temp copy, reads the updated bytes, replaces the vault with `std.os.replace_file_bytes_with_mode(..., .Synced, 0o600)` (preserves the vault's 0600 mode, fsync + rename), unlinks the temp, and reports CLI stderr on refusal. The original vault is never handed to the CLI.
- **vault_save** — fingerprint check → `write_through_cli` with `edit`, `--notes` (omitted when empty) and `--title` on rename → re-exports to return refreshed notes/fingerprint.
- **vault_add** — fingerprint check → `add -q --notes <notes> <temp> <title>` on a temp copy → atomic replace → re-export → `note_id` = the new entry's UUID found by title; a title held by a Recycle Bin entry yields the clear `recycle_conflict_reason` message.
- **vault_delete** — fingerprint check (`Vault changed on disk; delete refused`) → `write_through_cli` with `rm` → re-exports; the entry moves to KeePassXC's Recycle Bin, so it leaves `notes` but remains recoverable in KeePassXC.
- **std.os.Libc / FFI** — `std.sys` has no unlink/rename and its `write_durable`/`write_atomic` create the temp 0644, so KeeNote declares `ffi: Ffi {}` in `package.blood` solely to provide `std.os.Libc` in `main` (`replace_file_bytes_with_mode`, `unlink_quiet`). No crypto or KDBX parsing uses FFI.
- **keepassxc-cli 2.8.0 limits** — no custom fields (`--help-all` has no attribute flag); `import` only creates a new database; `edit --notes ""` is "not provided"; entries are addressed by title/path (`add` refuses a duplicate title; `edit --title` does not); `rm` moves entries to `Recycle Bin/` (recycled titles stay occupied until purged); wrong password exits 1.
