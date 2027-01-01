# AGENTS.md

## Blood

This is a Blood package (`package.blood` + `.blood` files).
Run `blood guide` for syntax/laws, `blood guide std` for typed stdlib signatures, and `blood guide list` for all topics.
Run `blood check` and `blood test` after edits (both auto-sync disk).

## Project

- Terms and definitions: docs/GLOSSARY.md.
- ADRs: docs/adr/*.md
- Planning: docs/planning/*.md.
- Main commands: justfile

## My Preferences

### Workflow

- Plan before code. Use the planning-with-files skill for multi-step work: one directory per feature in `docs/planning/NNNN-slug/` holding `task_plan.md`, `findings.md`, `progress.md`; validate with `check-complete.sh --validate task_plan.md` before reporting. Settle open decisions in the plan before writing code.
- Show progress live with the `todo` tool (rpiv todo): create tasks before starting and update status as each one changes.
- Ask with `ask_user_question` (rpiv ask) when a real decision, approval, or missing input blocks you; otherwise continue without asking.
- Quality over speed. Keep crypto, persistence, and data fidelity intact even when a shortcut would ship sooner.
- Verify before claiming: run the gates, render the UI (`./keenote --headless-render out.png --frames 30`), and report what you ran and saw. "Seemed" is not evidence.
- Answer how-to questions with the steps or command; edit files only when I ask.
- Work without subagents.
- My shell is nushell; give shell commands in nushell syntax.

### Repo and docs

- After behaviour changes, update `docs/GLOSSARY.md`, `README.md`, the relevant ADR, and the active plan files.
- Commit messages use conventional prefixes (`feat:`, `fix:`); no "Initial commit". But leave commits to user. can just give suggestions for commit messages.
