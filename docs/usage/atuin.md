# atuin

atuin records every command you run (directory, exit code, duration) in its own database
and syncs it across machines. It owns `^R`. zsh's native history still feeds Up/Down and
the grey suggestions; atuin does not replace those. Config: `dot_config/atuin/private_config.toml`.

## Day to day

- `^R` opens the full-screen search. Type to filter.
- `Enter` runs the selected command straight away (`enter_accept = true`).
- `Tab` puts it on the command line to edit first.
- `^R` again, inside the search, cycles the filter: global, host, session, directory.
- Up/Down at the prompt are zsh's prefix search, not atuin (`bind_up_arrow = false`).

## Keys in the search

| key | does |
|---|---|
| `^R` | switch filter mode |
| `↑↓` | move |
| `Enter` | run the command |
| `Tab` | edit the command |
| `Esc` | cancel |

## Tips

- `atuin stats` shows your most used commands.
- `atuin sync` syncs now; `atuin status` shows the last sync.
- Drop a command from atuin (e.g. a pasted secret): `atuin search --delete <query>`. Run it
  without `--delete` first to see what matches.
- New machine: `atuin login`, then `atuin sync` brings the history down.

## Upstream docs

- atuin: https://docs.atuin.sh/
- Key bindings: https://docs.atuin.sh/configuration/key-binding/
