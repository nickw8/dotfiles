# AGENTS.md

chezmoi source directory for macOS/WSL dotfiles. Files here map to `$HOME` via chezmoi
naming (`dot_` → `.`, `*.tmpl` → templated, `run_once_*` → one-shot setup scripts).

- Preview with `chezmoi diff`; apply with `chezmoi apply`. Never edit the target in `$HOME`
  directly — edit the source here.
- Repo tooling (`docs/`, `scripts/`, `AGENTS.md`) is not a dotfile: it must stay listed in
  `.chezmoiignore`, or `chezmoi apply` deploys it into `$HOME`.
- Secrets come from templates, never committed plaintext.

## zsh rollback and emergency shell

`chezmoi apply` runs `.chezmoiscripts/run_before_10-zsh-check.sh.tmpl` first: it renders the
source into a sandbox HOME, runs `zsh -n` on every zsh file and a startup smoke test, and
aborts the apply on failure, so a config that doesn't parse never reaches `$HOME`.
`zsh tests/zsh/rollback.test.zsh` proves it.

- **Emergency shell:** `/bin/zsh -f` skips every startup file. Use it when the configured
  shell won't start, then fix or roll back from there.
- **Undo one change:** each zsh change is one commit. `git revert <sha> && chezmoi apply`.
- **History:** native history lives in `$XDG_STATE_HOME/zsh/history`. It is seeded once from
  `~/.zsh_history`, which is only read and never modified. To restore it, delete
  `$XDG_STATE_HOME/zsh/history` and start a new shell: it reseeds from `~/.zsh_history`.
  Commands run since the seed are only in the deleted file and in atuin.
- **Back to Zinit:** Zinit was removed in `cb9fb20`, and its dirs are left on disk. Restore
  the previous config with
  `git checkout 4df9e74 -- dot_zshrc dot_zshenv dot_zprofile dot_config/zsh .chezmoiremove && chezmoi apply`.
  That config sets no `HISTFILE`, so zsh saves no native history; atuin still records.

## Agent skills

### Issue tracker

Human tickets in Jira (`EQ`); agent-authored work in `.tasks/`. See `docs/agents/issue-tracker.md`.

### Triage labels

Canonical role names, applied as Jira labels. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context — `CONTEXT.md` + `docs/adr/` at the root. See `docs/agents/domain.md`.
