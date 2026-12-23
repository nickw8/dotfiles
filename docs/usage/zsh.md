# zsh

The interactive shell on macOS and WSL. It starts with guards, key bindings and completion
already loaded, so the first command you type behaves like every later one. No plugin
manager: plugins are pinned by commit in `.chezmoiexternal.toml` and sourced in a fixed
order. How startup works in detail: [zsh-startup.md](../architecture/zsh-startup.md).

## Files

| File | Read by | Holds |
|---|---|---|
| `~/.zshenv` | every zsh, scripts too | PATH (Homebrew, mise shims), XDG dirs, locale, editor |
| `~/.zprofile` | login shells | OrbStack init, PATH order after `path_helper` |
| `~/.zshrc` | interactive shells | sources the modules below, one by one |
| `~/.config/zsh/*.zsh` | `.zshrc` | options, history, guards, completion, plugins, aliases, keys, prompt |
| `~/.config/zsh/functions/` | autoload | your own functions, one per file |

Edit the source in the chezmoi repo (`dot_zshrc`, `dot_config/zsh/…`), never the files in
`$HOME`. Then `chezmoi diff` and `chezmoi apply`. The apply refuses a config that does not
parse or start.

## Day to day

- **History:** native history is in `~/.local/state/zsh/history` and feeds Up/Down and the
  suggestions. atuin keeps its own full history for `^R` ([atuin.md](atuin.md)).
  A command that starts with a space is not saved.
- **Suggestions:** grey text after the cursor is a suggestion from history, then from
  completion. Accept it with `^ ` (Ctrl-Space) or Right arrow; `^_` (Ctrl-/) accepts and runs it.
  Buffers over 50 characters get no suggestion.
- **Completion and directory jumps:** Tab opens the fzf-tab picker; `cd x<Space><Tab>`
  opens zoxide's picker ([pickers.md](pickers.md), [completion.md](completion.md)).
- **Prod guards:** `kubectl`, `terraform` and `liquibase` ask you to type `yes` before a
  mutating command against a target whose name has `prod`, `production`, `prd` or `live`
  in it. Add exact names that lack those tokens to `PROD_TARGET_NAMES`
  (`dot_config/zsh/guards/config.zsh`). atmos is not guarded yet.
- **Aliases:** `k` = kubectl, `ls`/`ll`/`l`/`la` = eza, `cat` = `bat -pp`, `vi` = nvim, and the
  Oh My Zsh git aliases (`gst`, `gco`, `gp`, …). Full list: `alias`.

## Key bindings

Set once in `dot_config/zsh/keys.zsh`, the same in `main` and `viins`. `EDITOR=nvim`
(`dot_zshenv`) makes zsh link `main` to `viins`, so the prompt is in vi insert mode: Esc
switches to vi command mode, and `i` or `a` goes back to typing.

| key | widget | what it does |
|---|---|---|
| `^R` | `atuin-search` | search all history in atuin |
| `^[[A` | `up-line-or-beginning-search` | Up: previous command starting with what you typed |
| `^[OA` | `up-line-or-beginning-search` | Up (application keypad mode) |
| `^[[B` | `down-line-or-beginning-search` | Down: next command starting with what you typed |
| `^[OB` | `down-line-or-beginning-search` | Down (application keypad mode) |
| `^ ` | `autosuggest-accept` | Ctrl-Space: accept the suggestion |
| `^_` | `autosuggest-execute` | Ctrl-/: accept the suggestion and run it |
| `^I` | `fzf-tab-complete` | Tab: complete in the fzf-tab picker |
| `\e\e` | `sudo-command-line` | Esc Esc: put `sudo` in front of the line |

Esc Esc only works when both arrive within 10 ms (`KEYTIMEOUT=1` in `options.zsh`).
Typed by hand they usually don't, and the first Esc switches to command mode instead.

In the plain zsh completion menu, `^o` accepts the entry and opens the next completion.

## Tips

- **Shell won't start:** `/bin/zsh -f` starts zsh with no config. Fix or revert from there
  (`git revert <sha> && chezmoi apply`). Rollback details are in the repo's `AGENTS.md`.
- **Slow start:** `zsh tests/zsh/bench.zsh` measures it; budgets and history are in
  [zsh-benchmarks.md](../architecture/zsh-benchmarks.md).
- **See what a key does:** `bindkey '^R'`; list them all with `bindkey -M main`.
- **Bump a plugin:** change its SHA in `.chezmoiexternal.toml`, then `chezmoi apply`.

## Upstream docs

- zsh manual: https://zsh.sourceforge.io/Doc/Release/
- zsh-autosuggestions: https://github.com/zsh-users/zsh-autosuggestions
- fast-syntax-highlighting: https://github.com/zdharma-continuum/fast-syntax-highlighting
- Oh My Zsh git and sudo plugins: https://github.com/ohmyzsh/ohmyzsh/tree/master/plugins
- Powerlevel10k prompt: https://github.com/romkatv/powerlevel10k
