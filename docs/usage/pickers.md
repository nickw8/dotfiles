# Pickers: fzf-tab and zoxide

Two fzf pickers, with one look: list on top of the prompt line, sharp border, 45% of the
window high, match count inline. Both show their keys on a header line. The look is set
once, in `dot_config/zsh/plugins.zsh` (`_picker_look`).

## fzf-tab: Tab completion

Press Tab anywhere zsh completes (commands, flags, paths, git branches, kube contexts).
With more than one match, the matches open in fzf. Type to filter.

| key | does |
|---|---|
| `↑↓` | move |
| `Enter` | select the entry and close |
| `/` | select and continue: accept a directory and reopen completion inside it |
| `F1/F2` | previous / next group (e.g. local directories vs. the directory stack) |
| `Esc` | cancel |

Tip: `/` walks down a path in one picker session: `cd ~/pro<Tab>`, then `/` on `projects`,
then `/` on the next dir, then `Enter`.

## zoxide: jump to a directory

zoxide learns the directories you `cd` into and ranks them by how often and how recently
you used them. `cd` is zoxide (`--cmd cd`), so plain `cd` still works.

- `cd foo`: jump to the best match for `foo`.
- `cd foo bar`: best match containing `foo`, then `bar`.
- `cd foo<Space><Tab>`: pick from every match, with an `ls` preview below.
- `cdi`: the same picker over all known directories.

| key | does |
|---|---|
| `Tab/↑↓` | move (Shift-Tab moves up) |
| `Enter` | cd into the entry |
| `Esc` | cancel |

Tip: `zoxide query -ls` shows the ranking; `zoxide remove <dir>` drops a stale entry.

## Upstream docs

- fzf-tab: https://github.com/Aloxaf/fzf-tab
- zoxide: https://github.com/ajeetdsouza/zoxide
- fzf: https://junegunn.github.io/fzf/
