# Dotfiles: chezmoi + mise + zsh

My macOS and WSL dotfiles, managed with [chezmoi](https://www.chezmoi.io/). CLI tools come
from [mise](https://mise.jdx.dev/). zsh plugins are pinned by commit in
`.chezmoiexternal.toml` and sourced in an explicit order from `.zshrc`; no plugin manager.

## Prerequisites

### macOS

1. Xcode Command Line Tools, for `git`, `curl` and the system `/bin/zsh`:

   ```sh
   xcode-select --install
   ```

2. [Homebrew](https://brew.sh), installed to `/opt/homebrew` (`.zshenv` puts it on PATH).

3. Homebrew packages the config relies on:

   ```sh
   brew install gnupg ncurses docker
   brew install --cask ghostty orbstack font-symbols-only-nerd-font
   ```

   | Package | Used by |
   |---|---|
   | `gnupg` | `GPG_TTY` in `.zshenv`, commit signing |
   | `ncurses` | the terminfo path that `.zshenv` adds for Ghostty |
   | `docker` | its native zsh completion in Homebrew's `site-functions` (carapace excludes docker) |
   | `ghostty` | the terminal; `.zshenv` puts its `xterm-ghostty` terminfo first |
   | `orbstack` | the Docker runtime; `.zprofile` sources `~/.orbstack/shell/init.zsh` if present |
   | `font-symbols-only-nerd-font` | Powerlevel10k prompt icons |

### WSL (Ubuntu)

```sh
sudo apt install zsh git curl wslu   # wslu provides wslview (BROWSER in .zshenv)
chsh -s "$(command -v zsh)"
```

### mise tools

`chezmoi apply` installs mise (`run_once_02_install_mise.sh.tmpl`) and then every tool in
`dot_config/mise/config.toml.tmpl` with `mise install`. Nothing has to be installed by hand.
The shell needs these to be fully working:

| Tool | Role in the shell |
|---|---|
| `fzf` | fzf-tab completion UI |
| `zoxide` | `cd` replacement (`--cmd cd`) |
| `atuin` | history capture, sync and the Ctrl-R search |
| `carapace` (`github:carapace-sh/carapace-bin`) | completion for tools with no native zsh completer |
| `usage` | mise's own completion |
| `delta` | the `chezmoi diff` pager (`.chezmoi.toml.tmpl`) |
| `hyperfine` | `tests/zsh/bench.zsh` |

The atuin, carapace, k9s, usage and zoxide entries carry a `postinstall` hook that runs
`dotfiles-refresh-shell-assets <tool>`, which regenerates their zsh and Nushell init files.

The prod guards wrap `kubectl`, `terraform` and `liquibase`. `kubectl` is in the mise config;
`terraform` (through `tenv`) and `liquibase` are not, so install them if you use them:

```sh
mise use -g tenv liquibase
```

### Optional

- [Nushell](https://www.nushell.sh) (`nu`): its autoload files are generated either way, and
  validated with `nu --ide-check` when `nu` is installed.
- [zsh-bench](https://github.com/romkatv/zsh-bench), for the startup benchmarks:

  ```sh
  git clone https://github.com/romkatv/zsh-bench ~/.cache/zsh-bench
  ```

## Bootstrap

```sh
sh -c "$(curl -fsLS get.chezmoi.io)"
chezmoi init git@github.com:nickw8/dotfiles.git   # prompts once for the eq-recovery AWS SSO URL and account IDs
chezmoi diff
chezmoi apply
```

Those values go only into the local `~/.config/chezmoi/chezmoi.toml` (from
`.chezmoi.toml.tmpl`), and from there into `~/.config/aws/config`. They are never committed.

Every `chezmoi apply` first runs `.chezmoiscripts/run_before_10-zsh-check.sh.tmpl`. It renders
the source into a sandbox HOME, syntax-checks every zsh file and runs a startup smoke test,
and it aborts the apply if any of that fails.

## Usage

How to use each area day to day: keys, tips and links to the tools' own docs.

- [zsh](docs/usage/zsh.md): startup files, prod guards, key bindings
- [Pickers](docs/usage/pickers.md): fzf-tab Tab completion and zoxide `cd`
- [Completion](docs/usage/completion.md): native completers, mise stubs, carapace
- [mise](docs/usage/mise.md): tools, versions, per-project config
- [atuin](docs/usage/atuin.md): history search and sync

## Layout

| Path | Purpose |
|---|---|
| `dot_zshenv` | Every shell: XDG dirs, PATH, locale, mise shims |
| `dot_zprofile` | Login shells: OrbStack init |
| `dot_zshrc` | Interactive shells: sources the modules below in a fixed order |
| `dot_config/zsh/*.zsh` | Modules: options, history, guards, completion, plugins, keys, prompt, aliases |
| `dot_config/zsh/functions/` | Autoloaded functions |
| `dot_p10k.zsh` | Powerlevel10k prompt |
| `.chezmoiexternal.toml` | zsh plugins pinned by commit SHA |
| `dot_config/mise/config.toml.tmpl` | mise tools |
| `tests/zsh/` | Shell test suite and benchmarks (not deployed) |
| `docs/` | Architecture notes and benchmarks (not deployed) |

## Maintenance

- **Bump a zsh plugin:** replace its SHA in `.chezmoiexternal.toml`, then `chezmoi apply`.
- **Regenerate tool init files:** `dotfiles-refresh-shell-assets [tool]`.
- **Benchmarks:** `zsh tests/zsh/bench.zsh`; results are in `docs/architecture/zsh-benchmarks.md`.
- **Broken shell:** `/bin/zsh -f` starts zsh with no config. Then `git revert <sha> && chezmoi apply`.
