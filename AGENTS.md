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
- **Manual cleanup:** the old Zinit dirs under `~/.local/share/zsh/zinit` are unused. Delete
  them once you no longer need the Zinit rollback.

How startup works: `docs/architecture/zsh-startup.md`. The suite: `zsh tests/zsh/run.zsh`.

## zsh follow-ups

Not built yet, from the zsh-performance-architecture work:

- A guard for atmos: atmos runs terraform directly, so it is unguarded today.
- Tab completion for atmos. It needs a global atmos in mise, so the refresh hook can run
  `atmos completion zsh`.
- A full bug sweep of zsh-autosuggestions.
- One picker look: zoxide's `cd x<Space><Tab>` picker (`_ZO_FZF_OPTS`) should match fzf-tab's
  list (`zstyle ':fzf-tab:*' fzf-flags`). Today they differ in border, height and layout.
- Pin mise tool versions. Every tool is `latest` today, and auto-prune is on.
- Guards: read the url from liquibase's `liquibase.properties`, and handle kubectl
  `--kubeconfig` with multiple files.
- A WSL CI runner for `tests/zsh`.
- Move ZDOTDIR to `$XDG_CONFIG_HOME/zsh`, so `.zshrc` and `.zprofile` live under
  `dot_config/zsh`.
- A parity review for Nushell.
- User READMEs per area (usage, key bindings, tips, links to the tools' docs), zsh first,
  then mise, atuin and the rest.

## Agent skills

### Issue tracker

Human tickets in Jira (`EQ`); agent-authored work in `.tasks/`. See `docs/agents/issue-tracker.md`.

### Triage labels

Canonical role names, applied as Jira labels. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context — `CONTEXT.md` + `docs/adr/` at the root. See `docs/agents/domain.md`.
