# Workspace: Rex, Sesh and task worktrees

One Rex session per workspace: a repo, or one task worktree under
`~/projects/<repo>/.claude/worktrees/<task>`. Sesh opens and switches them; Rex holds the
tabs, panes, floats and agents. Keys: [rex.md](rex.md). Design and ownership:
[workspace architecture](../architecture/workspace.md).

## Workspaces

- `ctrl+a>o` opens the Sesh picker. It lists running sessions by name, then zoxide's
  history, then every repo and task worktree under `~/projects` (depth 1 and 2), each
  once. Type a ticket key, a repo or words from the path.
- Picking a running workspace switches to it; it never opens a second copy.
- `ctrl+a>b` goes back to the previous workspace.
- Names, once a session is open: a repo is its short name (`api`, `infra`); a ticket
  worktree is `<key>-<short>-<rest>` (`eq-6004-infra-eks-137-upgrade`); any other
  worktree is `<short>/<slug>` (`api/backmerge-sb01`). The key keeps the folder's case. A
  not-yet-opened dir shows as its `~/` path in the picker.
- Short names come from the team registry: `/workspace` or
  `~/.claude/skills/workspace/scripts/workspace.sh show` (the Aliases column). After a
  registry change or a new clone, run `workspace.sh refresh`, then `chezmoi apply`:
  the render reads `~/.claude/workspace/index.md` as it stands and never refreshes it.

**Task lifecycle** (engineer-claude):

![Task lifecycle and adopt: plan, execute, ctrl+a>t probes Sesh for the name and renames the session; close, then /project:done](../architecture/diagrams/workspace-2.png)

1. Pick the repo (`ctrl+a>o`) and run `/project:plan`.
2. `/clear`, then `/project:execute <task>`. It creates the worktree, which the picker now
   lists.
3. In the pane where execute ran, press `ctrl+a>t` (adopt). The session is renamed to the
   task's name, and the picker's task entry switches to it from then on. Outside
   `.claude/worktrees/`, or if that name is already open, it shows a notice and changes
   nothing.
4. Next task: pick the repo again, which opens a fresh repo session.
5. Close: kill the Rex session. That never deletes the worktree; `/project:done` does,
   and the entry leaves the picker.

**The workspace root.** `ctrl+a>v`, `ctrl+a>s`, `ctrl+a>c` and the floats open in the git
root of the focused pane (`git rev-parse --show-toplevel`). In a worktree that is the
worktree, even after `cd sub`. Outside a repo it is the pane's own directory. Ceiling: if
the focused pane has `cd`'d into another repo, the root follows it. Rex's native Cmd split
and new-tab keys keep Rex's own cwd behaviour, not this rule.

## Floats

One of each per tab, toggled by the same key: press to show, press again to hide.

| key | float | |
|---|---|---|
| `ctrl+a>p` | `scratch` shell | keeps running while hidden |
| `ctrl+a>e` | `edit`: nvim on `~/projects/notes.md`, root `$HOME` | closes when nvim exits |
| `ctrl+a>g` | `git`: LazyGit | closes when lazygit exits |

`scratch` and `git` open in the workspace root; `edit` always opens the notes file from
`$HOME`, so navigate from there. Plain `nvim` in a worktree's root reloads that
worktree's last editor session (persistence.nvim; `nvim <file>` does not).

## Agents

- `ctrl+a>a` opens Change Session (`session.switch`), a centered switcher with fuzzy search.
  It is centered only with the experimental New Quick Switcher on
  (`experiments.usesNewQuickSwitcher`, synced); without it, it pins to the tab bar.
- `cmd+.` toggles the Activity sidebar, grouped by priority (`activityGrouping = priority`),
  Blocked first.
- `cmd+p` jumps to any session, agent or block by name. `alt+cmd+[` (or `ctrl+a>b`)
  goes back.
- Notifications (Rex › Settings › Notifications): system notification and sound for
  Blocked and Error, notification only for Done, nothing for Working, idle excluded.
- Rex's Claude skill and hook come from Rex › Settings › Integrations › "Integrate with
  available agents". "Let agents name sessions" stays off: a renamed session would make
  Sesh open a duplicate.
- No permission prompt is auto-approved.

## Restore

| Event | Running programs | Layout | Editor state | Claude conversation |
|---|---|---|---|---|
| Quit and reopen Rex.app | kept (the server is detached) | kept | kept | kept |
| Server restart | not kept | restored, with labels | plain `nvim` relaunches with its session | `claude --resume <uuid>` |
| Rex update | probably not kept (it restarts the server; unconfirmed until AC-17) | restored | as server restart | as server restart |
| Reboot | not kept | from the snapshot at next server start | as server restart | as server restart |

Claude resumes only under `~/projects`; other agents' resume rules are off. A session
whose worktree was deleted reopens a shell in a fallback dir. A new session resumes a task
from its checkpoint (`/project:execute <task>`), not from a Claude session id.

Rex preferences are applied by `chezmoi apply` with `defaults write`. Restart Rex after an
apply that changes them. After changing a setting in the UI, run
`scripts/rex-defaults-capture`, then `chezmoi diff` and commit.

## Security

- No credentials or env vars in `~/.config/rex`, `~/.config/sesh` or the preferences
  plist.
- Rex listens on its unix socket only: no Tailscale, anonymous access or login server.
- Remote Control is on, because Sesh drives Rex through it; it is reachable only through
  that socket.
- Rex's snapshot (mode 0600) stores command lines. Don't pass secrets as flags.
- Terminal clipboard read is `allow`: any program in a pane can read the clipboard
  without a prompt (accepted risk, `docs/architecture/debt.md`).

## Checklist

The end-to-end walkthrough, by keyboard. Tick each once (AC-23):

- [ ] `ctrl+a>o` finds a repo, a never-visited task worktree and a zoxide dir; picking an
      open one switches instead of duplicating.
- [ ] Two tasks in one repo run side by side; `ctrl+a>v` and `ctrl+a>c` in each open in
      its own worktree, also after `cd sub`.
- [ ] `ctrl+a>p` three times: one scratch shell, same state, workspace root.
- [ ] `ctrl+a>g` opens in the worktree from `<worktree>/sub`; `ctrl+a>e` opens
      `~/projects/notes.md` from `$HOME`.
- [ ] Plain `nvim` in each of two worktrees reloads only its own session.
- [ ] Plan, execute, `ctrl+a>t`: the session takes the task's name, and the picker's task
      entry switches to it.
- [ ] Five Claude sessions in three workspaces, one blocked on a permission prompt:
      Activity lists it first; `cmd+p` jumps to it; `alt+cmd+[` returns; the others keep
      working.
- [ ] Quit and reopen Rex.app; then `rex server stop` and start: layouts, labels, nvim and
      Claude come back as the Restore table says.
- [ ] A shell with no Rex or Sesh on PATH starts cleanly.
- [ ] Rex idle CPU with five Claude sessions, recorded here: ______

## Upgrade and rollback

**Pins.** Sesh is pinned exactly in `dot_config/mise/config.toml.tmpl`
(`"aqua:joshmedeski/sesh" = "2.39.0"`). To upgrade, change the pin, `chezmoi apply`, then
`zsh tests/workspace/check.zsh discovery registry`. Rex auto-updates (accepted risk,
`docs/architecture/debt.md`). The last known-good build is **Rex 1.0.1 (build 2429)**.
Verify runs `rex config check` on the rendered config, so an update that breaks it shows
up there.

**Roll back the config.** chezmoi does not delete the targets of removed sources, so the
files go by hand:

```sh
git revert <sha>…          # the branch's commits
chezmoi apply
rm -r ~/.config/rex ~/.config/sesh
mise uninstall aqua:joshmedeski/sesh
```

Rex without `~/.config/rex/init.lua` falls back to its defaults. To go back to an older
Rex, reinstall the recorded build above. To pin an older Sesh instead, `mise install` the
previous pin.

**Roll back the app preferences** (only if you want Rex's defaults back; the revert stops
chezmoi writing them but leaves the values):

```sh
for k in appearance darkThemeID lightThemeID customThemes interfaceStyle \
  windowTransparencyPercent paneDensity tabStyle tabBarEdge tabIconTintMode \
  toolbarBehavior sidebarCollapsed terminalFontPointSize terminalCursorRounded \
  terminalSmoothCursorMovement terminalSmoothScrolling terminalClipboardReadAccess \
  terminalCustomSchemeLinks cursorShader cursorShadersEnabled quickTerminalStyle \
  usesAdvancedCustomization experiments.isAdvancedAppearanceEnabled \
  experiments.usesNewQuickSwitcher activityGrouping; do
  defaults delete com.superlogical.rex "Workspace.$k"
done
for k in SUAutomaticallyUpdate SUEnableAutomaticChecks rex.agents.names-sessions \
  rex.server.automatic-restart-enabled rex.developer-mode-enabled; do
  defaults delete com.superlogical.rex "$k"
done
```

Restart Rex afterwards.

**Revert the app settings** (Rex › Settings, not in defaults):

- Integrations › "Integrate with available agents" off. This removes Rex's skill and hook
  from `~/.claude`.
- Remote Control off. Sesh's Rex backend stops working, which no longer matters.
- Notifications back to their defaults.

`zsh tests/workspace/check.zsh rollback` rehearses the file steps in a sandbox HOME.
