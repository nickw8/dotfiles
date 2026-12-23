# zsh startup

How an interactive zsh starts on macOS and WSL. The goal is a shell that is complete
from the first command (guards, bindings and completions are all loaded before the first
prompt is usable) and fast. Nothing is fetched or compiled at startup: `chezmoi apply`
installs the pinned plugins and zcompiles them. `tests/zsh/docs.test.zsh` checks this
file against the code.

Non-interactive shells (`zsh -c`) read only `~/.zshenv`. It sets `PATH`, including the
mise shims dir, plus XDG, locale, pager and editor variables. Login shells then read
`~/.zprofile`, which only puts the `PATH` order back after `path_helper` reorders it.

The two diagrams below come from `docs/architecture/diagrams/zsh-startup.drawio`, which
you can edit in draw.io. After an edit, re-export the PNGs with
`uv run ~/.claude/skills/diagram/scripts/drawio.py export docs/architecture/diagrams/zsh-startup.drawio --png-dir docs/architecture/diagrams`
and delete the PDF it writes beside the file. `docs.test.zsh` checks that page 1 lists the
same steps, in the same order, as `dot_zshrc`.

## Startup sequence

![Startup order: shell kinds, the 11 .zshrc steps in order, and the ordering rules they carry](diagrams/zsh-startup-1.png)

`~/.zshrc` (`dot_zshrc`) sources one named file per step, in this order, with no wildcard
sourcing:

1. p10k instant prompt, from `$XDG_CACHE_HOME/p10k-instant-prompt-<user>.zsh`. It must
   stay first.
2. `dot_config/zsh/options.zsh`: shell options.
3. `dot_config/zsh/history.zsh`: native history.
4. `dot_config/zsh/guards/config.zsh`, `dot_config/zsh/guards/core.zsh` and
   `dot_config/zsh/guards/tools.zsh`: the prod guards, loaded synchronously so they exist
   before the first command.
5. `dot_config/zsh/functions.zsh`: autoloads `functions/`.
6. `dot_config/zsh/completion.zsh`: fpath, zstyles, a single `compinit`, then carapace.
7. `eval "$(mise activate zsh)"`, at runtime.
8. `dot_config/zsh/plugins.zsh`: the plugins, in the order shown in the plugin matrix
   below.
9. `dot_config/zsh/aliases.zsh`.
10. `dot_config/zsh/keys.zsh`: every key binding.
11. `dot_config/zsh/prompt.zsh`: the AWS SSO expiry hook, the p10k theme and `~/.p10k.zsh`.

compinit runs before `mise activate` on purpose. `mise activate` runs hook-env straight
away, and hook-env calls `compinit -i`. With compsys already loaded, that call does
nothing. If mise came first, its call would build the dump and our compinit would then
run a second time, which is the double run the migration removed.

## Plugin and integration ownership

Plugins come from `.chezmoiexternal.toml` as archives pinned by commit SHA, installed
under `$XDG_DATA_HOME/zsh/plugins`. Tool integrations are files in
`~/.config/zsh/vendors/`, written by `dotfiles-refresh-shell-assets`. `plugins.zsh`
sources them in this order:

| order | source | owner | why here |
|---|---|---|---|
| 1 | `fzf-tab/fzf-tab.plugin.zsh` | plugin, pinned | after compinit, before anything that wraps widgets |
| 2 | `vendors/zoxide.zsh` | zoxide (`--cmd cd`) | — |
| 3 | `vendors/atuin.zsh` | atuin: capture, sync and the `atuin-search` widget | its own bindings are off (`bind_up_arrow`, `bind_ctrl_r = false`) |
| 4 | `ohmyzsh/lib/git.zsh` | Oh My Zsh, pinned | needed by the git plugin |
| 5 | `ohmyzsh/plugins/git/git.plugin.zsh` | Oh My Zsh, pinned | git aliases; `git version` comes from a daily cache |
| 6 | `ohmyzsh/plugins/sudo/sudo.plugin.zsh` | Oh My Zsh, pinned | `sudo-command-line` widget |
| 7 | `ohmyzsh/plugins/command-not-found/command-not-found.plugin.zsh` | Oh My Zsh, pinned | not on macOS, which has no handler |
| 8 | `fast-syntax-highlighting/fast-syntax-highlighting.plugin.zsh` | plugin, pinned | wraps widgets; must load before autosuggestions |
| 9 | `zsh-autosuggestions/zsh-autosuggestions.zsh` | plugin, pinned | wraps widgets last. Uses `STRATEGY=(history completion)` and `MANUAL_REBIND=1` |

Elsewhere: `completion.zsh` sources `vendors/carapace.zsh`; mise activates from
`.zshrc`; `prompt.zsh` sources `powerlevel10k/powerlevel10k.zsh-theme`.

## Completion ownership

compinit runs once in `completion.zsh`, with its security check (no `-C`, no `-u`).
Completers register in this order, and a later one replaces an earlier one:

| commands | owner | how |
|---|---|---|
| git, docker, brew, mise | native `_<cmd>` on fpath | `CARAPACE_EXCLUDES=git,docker,brew,mise` when `vendors/carapace.zsh` is generated |
| argocd, bat, chezmoi, delta, dive, fd, gh, glab, helm, istioctl, k9s, kubectl, kustomize, lazygit, rg, usage, uv, uvx, yq | mise stub | hook-env registers `compdef` stubs. On first Tab, a stub runs `mise completion zsh --tool <t>` for the active version. carapace stays as the fallback where the tool isn't active |
| terraform, aws and the rest of carapace's set | carapace | `_carapace_completer` |
| atmos | none | follow-up |

`CARAPACE_BRIDGES` is unset. Every command the bridges would add already has a native
completer.

**mise hook-env cost** (spec D-7). The first hook-env at startup takes about 36 ms: about
20 ms of that is `mise env`, and about 15 ms is the compdef stubs. After that it costs about
5.6 ms per prompt, and about 7 ms per precmd in the full config. mise has no setting that
turns the stubs off, and `hook_env.chpwd_only` gave no gain.

## Key bindings

`keys.zsh` sets every binding once, in both the `main` and `viins` keymaps, after every
plugin that defines a widget has loaded. It also re-binds `^I` and `\e\e`, which fzf-tab and
sudo bind when they load.

| key | widget | from |
|---|---|---|
| `^R` | `atuin-search` | atuin |
| `^[[A` | `up-line-or-beginning-search` | zsh |
| `^[OA` | `up-line-or-beginning-search` | zsh |
| `^[[B` | `down-line-or-beginning-search` | zsh |
| `^[OB` | `down-line-or-beginning-search` | zsh |
| `^ ` | `autosuggest-accept` | zsh-autosuggestions |
| `^_` | `autosuggest-execute` | zsh-autosuggestions |
| `^I` | `fzf-tab-complete` | fzf-tab |
| `\e\e` | `sudo-command-line` | Oh My Zsh sudo |

`menuselect` also binds `^o` to `accept-and-infer-next-history`.

## Caching and invalidation

![Cache writers: what chezmoi apply, mise postinstall and the running shell each write, and what invalidates it](diagrams/zsh-startup-2.png)

| cache | written by | invalidated when |
|---|---|---|
| plugin dirs under `$XDG_DATA_HOME/zsh/plugins` | `chezmoi apply` (`.chezmoiexternal.toml`) | a pin's URL changes |
| `.zwc` beside each plugin and config file | `.chezmoiscripts/run_onchange_after_20-zsh-zcompile.sh.tmpl` at apply time | a pin or a zsh source changes the hash in the script. Between applies, zsh skips a `.zwc` that is older than its source, so a hand edit takes effect |
| `$XDG_CACHE_HOME/zsh/zcompdump` and its `.zwc` | `compinit` in `completion.zsh` | the number of completion files on fpath changes, or the zsh version does. A file edited or swapped in place, with the count unchanged, is not picked up: delete the dump. The `.zwc` is recompiled when it is missing or not newer than the dump |
| `~/.config/zsh/vendors/*.zsh` (carapace, zoxide, atuin, k9s) and the Nushell autoload files | `dotfiles-refresh-shell-assets <tool>` | the tool's mise `postinstall` hook runs. Each write is atomic and validated, and a failed write keeps the last good file |
| `$XDG_CACHE_HOME/zsh/compcache` | compsys `use-cache` | per completer |
| AWS SSO expiry (`_aws_sso_expiry`, in memory) | precmd hook in `prompt.zsh` | the mtime of `$AWS_CONFIG_FILE` or the profile's token file changes |
| p10k instant prompt | Powerlevel10k | managed by p10k |
| `$XDG_STATE_HOME/zsh/history` | zsh, seeded once from `~/.zsh_history` | never. Delete it to reseed (see AGENTS.md) |

**Bumping a plugin (zsh-plugins-bump).** In `.chezmoiexternal.toml`, replace the pin's SHA
with a newer commit from the plugin's default branch, then run `chezmoi apply`. The new URL
triggers a re-download, the changed hash re-runs zcompile, and the run_before check tests
the result before it lands.

## Budgets

Hard caps (spec D-12) are medians of 16 zsh-bench iterations in a sandbox HOME:
first_prompt ≤ 40 ms, first_command ≤ 250 ms, command_lag ≤ 14 ms, input_lag ≤ 5 ms, and
`zsh -c true` ≤ 8 ms. On top of the caps, a run fails if any metric is more than 20% over
`tests/zsh/bench-baseline.<os>`. `zsh tests/zsh/bench.zsh --check` enforces both.

Accepted debt: first_command is about 200 ms, above zsh-bench's 150 ms perceptibility
threshold. The prompt itself draws in about 19 ms (instant prompt). Runtime mise is the
largest single cost, and dropping it would lose per-directory `[env]` and the mise
completion stubs.

For the per-component cost breakdown, the before and after results, and how to measure,
see [zsh-benchmarks.md](zsh-benchmarks.md).
