# mise

mise installs every CLI tool and language runtime (node, python, kubectl, fzf, atuin, …)
and puts the right version on PATH. One global list, `dot_config/mise/config.toml.tmpl`,
plus a `mise.toml` or `.mise.toml` in any project that needs other versions. mise also
sets env vars from those files (`[env]`) as you `cd`.

Scripts and IDEs that never start an interactive shell still see the tools: `~/.zshenv`
puts mise's shims dir on PATH. Interactive shells run `mise activate zsh` on top.

## Day to day

- **Add a tool everywhere:** add it to `dot_config/mise/config.toml.tmpl`, then run
  `chezmoi apply` and `mise install`. `chezmoi apply` only writes the config: it runs
  `mise install` once, on a new machine (`run_once_02_install_mise.sh.tmpl`).
  `mise use -g <tool>` works too, but chezmoi overwrites it on the next apply unless you
  copy it into the source.
- **Pin a version in a project:** `mise use <tool>@<version>` in that directory writes
  its `mise.toml`.
- **What's active here:** `mise ls --current`; where a binary comes from: `mise which <tool>`.
- **Update:** `mise upgrade`. Most global entries are `latest`.
- **A tool you just installed isn't found in a script:** `mise reshim`.

## Tips

- `mise doctor` explains most PATH or activation problems.
- Some tools (atuin, carapace, k9s, usage, zoxide) have a `postinstall` hook that runs
  `dotfiles-refresh-shell-assets <tool>`, which rewrites their zsh and Nushell init files.
  Run it by hand after a manual install: `dotfiles-refresh-shell-assets atuin`.
- mise also provides completion for many tools on first Tab ([completion.md](completion.md)).
- `mise run` runs tasks from a project's `mise.toml`; `mise tasks` lists them.

## Upstream docs

- mise: https://mise.jdx.dev/
- Config files: https://mise.jdx.dev/configuration.html
- Registry (tool names): https://mise.jdx.dev/registry.html
