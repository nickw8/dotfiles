# Rex: keys and settings

Rex is the terminal: sessions (one per workspace), tabs, panes, floats and agent Activity.
Its config is `dot_config/rex/` (one concern per file, loaded by `init.lua`). The
workflow these keys serve: [workspace.md](workspace.md).

## Keybindings

Prefix `Ctrl+A`, then the key (`ctrl+a>o` = press Ctrl+A, release, press `o`). The letters
follow common tmux `C-a` layouts. Why a prefix: [ADR 0001](../adr/0001-workspace-keymap.md).

| key | does |
|---|---|
| `ctrl+a>o` | workspace picker (Sesh) |
| `ctrl+a>b` | previous workspace (`sesh last`) |
| `ctrl+a>r` | project scripts (`sesh scripts`) |
| `ctrl+a>t` | adopt task: rename this session to its worktree's name |
| `ctrl+a>a` | Change Session: centered, searchable session switcher |
| `ctrl+a>x` | Close Session (Rex's Undo Close reopens it) |
| `ctrl+a>p` / `e` / `g` | toggle the scratch shell / nvim / LazyGit float |
| `ctrl+a>v` / `s` | split right / down, in the workspace root |
| `ctrl+a>c` | new tab, in the workspace root |
| `ctrl+a>n` / `shift+n` | next / previous tab |
| `ctrl+a>h/j/k/l` | focus the pane left / down / up / right |
| `ctrl+a>shift+h/j/k/l` | resize mode: `h/j/k/l` repeat, `Esc` or `Enter` leaves |
| `ctrl+a>z` | zoom the pane |
| `ctrl+a>y` / `[` | copy mode (vi keys) |
| `ctrl+a>?` | key hints |
| `ctrl+a>ctrl+a` | send a literal Ctrl+A to the program |

Rex's own keys stay bound:

| key | does |
|---|---|
| `cmd+1..9` | go to tab |
| `cmd+t` | new tab (Rex's cwd rule, not the workspace root) |
| `cmd+k` | switch session |
| `cmd+p` | go to anything: session, agent, block |
| `cmd+.` | Activity sidebar |
| `alt+cmd+[` / `]` | back / forward |
| `shift+cmd+enter` | zoom |
| `shift+cmd+c` | copy mode |

## Tips

- Ctrl+A at line start in zsh or Claude Code: press it twice, or use `Home`. In nvim,
  increment is `ctrl+a>ctrl+a`.
- A blocked agent in another workspace: `cmd+.`, pick it, then `alt+cmd+[` to get back.
- `rex config check ~/.config/rex/init.lua` validates the config without reloading it.
- `zsh tests/workspace/check.zsh rex` checks every prefix key is bound and no
  macOS-reserved Cmd key is.

## App settings

Most app preferences are applied by chezmoi (`.chezmoitemplates/rex-defaults.plist`;
refresh it with `scripts/rex-defaults-capture`). Restart Rex after an apply that changes
them. Smooth cursor movement and smooth scrolling stay off: with them on, Rex 1.0.1 on
macOS 27 with a ProMotion display stops repainting tabs until you switch tab, and then
shows a frame one event behind.

These are set by hand, in Rex › Settings:

- Integrations: "Integrate with available agents" on (installs Rex's Claude skill and
  hook; check with `rex skill status`). "Let agents name sessions" off.
- Notifications: Blocked and Error, system notification and sound. Done, notification
  only. Working, nothing. Idle excluded.
- Remote Control: on (Sesh needs it).
- Updates: automatic. Last known-good build: 1.0.1 (build 2429).

## Docs

- Rex docs: https://www.superlogical.com/rex/docs
- Key sequences and modes: https://www.superlogical.com/rex/docs/customize/key-modes.md
- Session restore: https://www.superlogical.com/rex/docs/features/session-restore.md
- Resume rules: https://www.superlogical.com/rex/docs/customize/resume-rules.md
- Sesh: https://github.com/joshmedeski/sesh
