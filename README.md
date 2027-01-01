# KeeNotes

Keynote is a 100% Blood desktop Markdown editor: one window, a source-first editor, plain `.md` files. It is the editor MVP of KeeNotes, whose target architecture — KDBX 4.x vault, note IDs, `keenotes://` links and backlinks, daily notes — is specified in `docs/adr/0001-initial-adr.md`. Today's build saves plain Markdown; no vault exists yet.

## Run

```sh
just run     # build and open the Keynote window
just --list  # every task: check, test, lint, fix, build, release, ci, ...
```

Needs the Blood toolchain (`blood`) and `just`; recipes run under nushell. Run `just check` and `just test` after edits.

## What works today

- **Editor** — one `ui.SharedDocument` in a `v.editor` pane, source-first Markdown.
- **Save** — the top bar's File field sets the target (default `note.md`); Save or Cmd+S writes the document text there and reports `Saved to <path>` / `Save failed: ...` in the status line.
- **Sidebar** — the **Files** button opens a 200 pt left panel listing `.md` / `.markdown` files in the working directory, sorted. Clicking a file loads it into the editor and updates the File field; a missing file reports `Open failed` and keeps the current text.

Not built yet: KDBX storage, KeeNotes IDs, links and backlinks, daily notes, entry history, autosave, auto-lock.

## Map

| File | Use it for |
| --- | --- |
| `main.blood` | The whole app: `Msg`, `State`, `draw`, `list_notes`, `open_note`, `replace_text`, `save_text`, `main`, and the headless tests. |
| `docs/adr/0001-initial-adr.md` | KeeNotes architecture, non-negotiables, data model, vault lifecycle, MVP order. Read before adding storage, note identity, or link behaviour. |
| `GLOSSARY.md` | Exact terms for the project, the Blood toolchain, and the editor (`SharedDocument`, `pane`, `basis`, sidebar, …). Read when a name needs its definition. |
| `AGENTS.md` | Blood package rules for this repo. |
| `justfile` | Task recipes; see `just --list`. |
| `package.blood`, `package.lock` | Package manifest and dependency pins: `ui`, `ui.app`, `ui.doc`, `ui.authority`. |
