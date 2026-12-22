# AGENTS.md

chezmoi source directory for macOS/WSL dotfiles. Files here map to `$HOME` via chezmoi
naming (`dot_` → `.`, `*.tmpl` → templated, `run_once_*` → one-shot setup scripts).

- Preview with `chezmoi diff`; apply with `chezmoi apply`. Never edit the target in `$HOME`
  directly — edit the source here.
- Repo tooling (`docs/`, `scripts/`, `AGENTS.md`) is not a dotfile: it must stay listed in
  `.chezmoiignore`, or `chezmoi apply` deploys it into `$HOME`.
- Secrets come from templates, never committed plaintext.

## Agent skills

### Issue tracker

Human tickets in Jira (`EQ`); agent-authored work in `.tasks/`. See `docs/agents/issue-tracker.md`.

### Triage labels

Canonical role names, applied as Jira labels. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context — `CONTEXT.md` + `docs/adr/` at the root. See `docs/agents/domain.md`.
