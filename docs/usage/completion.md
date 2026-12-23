# Completion

Tab completes commands, flags, files and values such as git branches or kube contexts.
The matches open in the fzf-tab picker ([pickers.md](pickers.md)). Matching ignores case
and matches anywhere in a name: `load<Tab>` can complete `Downloads`.

Three sources, and each command uses exactly one:

| Source | Covers | How it gets there |
|---|---|---|
| native zsh completers | git, docker, brew, mise and zsh built-ins | on `fpath` (Homebrew `site-functions`, `~/.local/share/zsh/site-functions`) |
| mise stubs | tools mise installs, e.g. kubectl, helm, gh, glab, argocd, chezmoi, rg, uv | on first Tab, mise runs the tool's own `completion zsh` for the active version |
| carapace | terraform, aws and hundreds more with no native completer | `~/.config/zsh/vendors/carapace.zsh` |

atmos has no completion yet.

## Day to day

- Tab once: complete or open the picker. In the picker, `/` descends into a directory.
- `cd <Tab>` lists local directories first, then the directory stack, then `cdpath`.
- `kill <Tab>` lists your processes, coloured by PID.

## Tips

- **New completer not picked up:** delete the dump and start a new shell:
  `rm ~/.cache/zsh/zcompdump*`. zsh rebuilds it on its own only when the number of
  completion files changes.
- **Which completer runs for a command:** `print $_comps[kubectl]`.
- **carapace for one command by hand:** `carapace <cmd> zsh`; list everything it knows:
  `carapace --list`.
- carapace's set is fixed when `vendors/carapace.zsh` is generated: change the excludes in
  `dotfiles-refresh-shell-assets`, then run `dotfiles-refresh-shell-assets carapace`.

## Upstream docs

- zsh completion system: https://zsh.sourceforge.io/Doc/Release/Completion-System.html
- carapace: https://carapace.sh/
- mise completions: https://mise.jdx.dev/cli/completion.html
