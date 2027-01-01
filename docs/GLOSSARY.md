# Glossary

Terms used in this repo. Architecture terms come from `docs/adr/0001-initial-adr.md`; editor terms from `main.blood`.

## Project

- **KeeNotes** — the intended app: local-first, cross-platform Markdown notes stored in a KeePass KDBX 4.x vault, written 100% in Blood.
- **keynote** — the Blood package name (`package.blood`, entry `keynote.main`), and the built executable `./keynote` in the repo root (Mach-O arm64, gitignored, produced by `blood build`). The window title is **Keynote**.
- **vault** — a KDBX 4.x file. Unlock with a master password, decrypt, then edit; every change is pending until the vault is saved.
- **KDBX** — KeePass database format. The only authoritative store; standard KeePassXC must open what KeeNotes writes. Not yet implemented: the current MVP saves plain `.md`.
- **KeeNotes.ID** — custom KDBX string field on each entry holding the note's UUIDv7. Distinct from the native KDBX entry UUID.
- **UUIDv7** — time-ordered UUID; the note's identity. Never reused after deletion.
- **keenotes:// link** — ID-based Markdown link in the form `keenotes://note/` plus the target's UUIDv7. Renaming a note keeps the ID and existing link text; resolve by ID, never by title.
- **backlinks** — notes that link to a given note, derived by scanning `keenotes://` references. Never stored; `keenotes://` inside fenced code blocks does not count.
- **daily notes** — notes created from a Markdown template, found by a deterministic date rule so a date never gets duplicates.
- **in-memory index** — disposable lookup/backlink index; SQLite is deferred.
- **inactivity save timeout** — persist pending changes after idle time. Separate from **auto-lock**, which saves, locks and clears decrypted data from memory.
- **Syncthing** — the expected external sync mechanism; KeeNotes has none built in. On an external edit of an open vault, offer Cancel, Reload, or Back up then reload; never silently overwrite.
- **MVP** — per `docs/adr/0001-initial-adr.md`: KDBX encryption + KeePassXC interop, create/edit/delete Markdown notes, UUIDv7 identities, ID links + backlinks, template daily notes.

## Repo and Blood toolchain

- **Blood** — the language (toolchain 0.0.29). One package per file; entry files declare `namespace keynote`.
- **package.blood** — manifest: name `keynote`, version `0.1.0`, entry `keynote.main`, deps `ui`, `ui.app`, `ui.doc`, `ui.authority`. `ui` carries `allow_ffi` and the `blood_ui_live_relayout_cb` callback grant.
- **package.lock** — resolved dependency pin.
- **main.blood** — the whole application: `Msg`, `State`, `draw`, `save_text`, `main`, two tests.
- **note.md** — default save target, relative to the working directory; replaced with the editor's committed text on each Save. The repo-root copy is sample output, untracked.

## Editor (current MVP)

- **SharedDocument** (`ui.SharedDocument`) — the single editable text buffer: text, revision, undo/redo. Created with `new(id, text, HistoryLimit, cap)`. Not `Storable`, so it lives in `State` directly.
- **pane** (`ui.authority.Owner`) — mount handle from `doc.mount(key, window)`; `v.editor(...)` takes the document and its pane together.
- **EditorChange** — edit message from the editor: document owner, target, and a `FieldChange { operation, selection, text, basis }`.
- **basis** — the document revision an edit was made against. `apply_change` rejects a stale basis; the view refetches.
- **EditorSpec** — editor layout config `{ w, h, font, style }`; the MVP passes `{ h: .Fill }`.
- **Msg** — app message enum: `Edited(EditorChange)`, `Path(str)`, `Save`, `ToggleSidebar`, `Open(str)`.
- **State** — `{ doc, pane, path, status, sidebar_open, files }`.
- **status** — one-line state: `Not saved`, `Unsaved changes`, `Saved to <path>`, `Save failed: <error>`, `Enter a file path`, `Opened <path>`, or `Open failed: <path>`.
- **sidebar** — collapsible 200 pt left panel, closed by default; toggled by the `Files`/`Hide` button in the top bar. Lists `.md`/`.markdown` files in the working directory via `v.scroll` and `ui.kit.button`; clicking one opens it.
- **files** — `Vec<str>` of sidebar entries from `list_notes` (`std.sys.Fs.list`, sorted). Refreshed when the sidebar opens and after Save.
- **list_notes** — `fn list_notes(dir) -> Vec<str> needs { std.sys.Fs }`: `.File` entries whose name ends with `.md`/`.markdown`, sorted.
- **open_note** — reads the file and replaces the document text through `apply_change` (`.Paste` full-span when non-empty, `.Cut` when empty); updates `path` and `status`; missing/unreadable files leave the document untouched.
- **replace_text** — helper doing the full-span `apply_change` (`Paste` or `Cut`) on the mounted pane.
- **save_text** — writes `doc.text()` to `s.path` with `std.sys.write_text`; needs `std.sys.Fs`; refuses an empty path.
- **MemFs** — fake filesystem the save test runs under (`provide { std.sys.MemFs }`).
