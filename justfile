# keynotes command runner (Blood package)

set shell := ["nu", "-c"]

alias c := check
alias t := test
alias b := build
alias r := run
alias l := lint
alias f := fix
alias p := push

# blood from PATH, falling back to the toolchain symlink
blood := `let p = (which blood | default [] | get -o path.0); if $p == null { $nu.home-dir | path join ".blood" "bin" "blood" } else { $p }`

# List recipes
default:
    @just --list

# Typecheck & ownership check (auto-syncs disk)
check:
    {{blood}} check

# Run tests (flags pass straight through, e.g. just test -k save)
test *args:
    {{blood}} test {{args}}

# Run tests in release mode
test-release:
    {{blood}} test --release

# Lint (soundness, style, dead code)
lint:
    {{blood}} lint

# Apply automatic lint fixes
fix:
    {{blood}} lint --fix

# Build dev binary -> ./keynote
build:
    {{blood}} build

# Build optimized binary -> ./keynote
release:
    {{blood}} build --release

# Run the app (dev); app args after --, e.g. just run -- --help
run *args:
    {{blood}} run {{args}}

# Run the app (release); app args after --, e.g. just run-release -- --help
run-release *args:
    {{blood}} run --release {{args}}

# Full gate: lint, typecheck, test, release build
ci: lint check test release

# Refresh dependency lock after editing package.blood
deps:
    {{blood}} pkg update

# Print the package/module outline
map:
    {{blood}} map

# Blood guide (default overview), e.g. just guide std
guide topic="":
    {{blood}} guide {{topic}}

# Remove build artifacts (.blood/, ./keynote)
clean:
    rm -rf .blood keynote

commit message:
    jj commit -m "{{ message }}"
    jj bookmark set main --revision @-

# Point main at the last commit and push it to origin
push:
    jj git push --remote origin --bookmark main


# ── Version control (backup remotes) ─────────────────────────────────────────────────

github-init username repo-name:
    jj git remote add github https://github.com/{{username}}/{{repo-name}}.git
    jj bookmark track main --remote=github
    jj git push --remote github

github-push-init:
    jj bookmark track main --remote=github
    jj git push --remote github --bookmark main

github-push:
    jj git push --remote github --bookmark main
