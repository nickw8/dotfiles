# 1. A Ctrl+A prefix keymap in Rex

Date: 2026-12-22 · Status: accepted

## Context

The workspace needs about twenty bindings: picker, previous workspace, floats, splits,
tabs, pane focus, resize, zoom, copy mode, adopt task, Activity. Rex binds most of the
free Cmd keys already, macOS reserves others (`cmd+h`, `cmd+m`, `cmd+q`, `cmd+tab`,
`cmd+space`, `` cmd+` ``), and a later tmux config for coworkers should be able to reuse
the same letters.

## Decision

Bind every workspace action as a Rex key sequence behind `Ctrl+A` (`ctrl+a>o`), with
letters from common tmux `C-a` layouts (`v`/`s` split, `c` new tab, `p` popup, `z` zoom,
`[` copy mode). `ctrl+a>ctrl+a` sends a literal Ctrl+A with Rex's native `pane.send_key`,
like tmux `send-prefix`. Rex's own Cmd defaults stay bound as secondary keys. Sesh's
loader is set up with these keys, not its Cmd defaults. The table is in
`docs/usage/rex.md`; the bindings are `dot_config/rex/keys.lua` and `dot_config/rex/init.lua`.

## Consequences

- One keymap for Rex now and tmux later; no macOS-reserved key is taken.
- Ctrl+A for line-start (zsh, Claude Code) and nvim increment takes a double press;
  `Home` also covers line-start.
- Every action costs two keystrokes. The most frequent jumps (`cmd+p`, `cmd+.`,
  `alt+cmd+[`) stay one chord through Rex's defaults.
- `zsh tests/workspace/check.zsh rex` asserts every prefix key is bound and no reserved
  Cmd key is; `live-prefix` asserts the passthrough.

Rejected: Cmd-direct bindings. They collide with Rex and macOS defaults and do not carry
over to tmux.
