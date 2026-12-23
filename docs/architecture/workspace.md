# Workspace architecture

How the Rex + Sesh workspace is put together. Using it: `docs/usage/workspace.md`. The
decisions and their sources: the `workspace-management-architecture` task spec.

## Ownership

One owner per responsibility, and no second source of truth. This repo adds no workspace
CLI, daemon, registry or session-ID store.

| Responsibility | Owner |
|---|---|
| Task identity and lifecycle; branches and worktrees | engineer-claude |
| Discovery, switching, session creation | Sesh |
| Sessions, tabs, panes, floats, Activity, restore | Rex |
| Rex app preferences | chezmoi allowlist (`.chezmoitemplates/rex-defaults.plist`) |
| Editor state | persistence.nvim (LazyVim built-in) |
| Directory history | zoxide |
| Config | chezmoi |

| File | Concern |
|---|---|
| `dot_config/rex/init.lua` | entry: loads the modules, sets Sesh's keys and the resume rules |
| `dot_config/rex/keys.lua` | the Ctrl+A prefix table, root-cwd splits and tabs, resize mode |
| `dot_config/rex/root.lua` | the workspace root (below) |
| `dot_config/rex/floats.lua` | the per-tab float toggle |
| `dot_config/rex/task.lua` | adopt task (`ctrl+a>t`) |
| `dot_config/rex/sesh.lua` | Sesh's Rex plugin loader, vendored so `sesh rex install` never edits `init.lua` |
| `dot_config/sesh/sesh.toml.tmpl` | Sesh config: discovery, naming rules from the registry |
| `dot_config/sesh/executable_dirs` | the frecency list command |
| `.chezmoiscripts/run_onchange_after_30-rex-defaults.sh.tmpl` | writes the allowlisted preferences, one `defaults write` per key |

## Discovery

![Discovery and connect: zoxide and ~/projects feed Sesh's list command, chezmoi renders the name rules from the registry, the picker connects a Rex session, and root.lua derives the workspace root](diagrams/workspace-1.png)

The diagrams here come from `docs/architecture/diagrams/workspace.drawio`, which you can
edit in draw.io. After an edit, re-export the PNGs with
`uv run ~/.claude/skills/diagram/scripts/drawio.py export docs/architecture/diagrams/workspace.drawio --png-dir docs/architecture/diagrams`
and delete the PDF it writes beside the file.

Sesh's single `[frecency] list_command` runs `~/.config/sesh/dirs`. It prints zoxide's
ranked list, then every `~/projects/{*,*/*}` repo and `.claude/worktrees/*` worktree at
score 0, each path once. Fixed-depth globs only: no git call, no `**`, missing dirs
skipped. zoxide stays the only history store; Sesh's own store is unused.

Rejected: a `**` glob (walks whole trees on every open); one `[[source]]` per repo (94 git
calls and a second naming rule); zoxide alone (misses never-visited worktrees).

**Naming** is Sesh's native namer with `[[name_substitution]]` regex rules, no naming
code. Rules anchored to each registry clone's path (generated at `chezmoi apply` from
`~/.claude/workspace/index.md`, the table `workspace.sh refresh` writes, by `origin` URL)
come first, then the ticket-key rules. The render only reads the index, so applying never
writes `~/.claude`; a table it cannot parse fails the apply rather than dropping the rules.
Without the index no alias rules render and names fall back to basenames. Sesh 2.39.0 names
only at `sesh connect`, so the picker lists unopened dirs as `~/` paths.

**Root.** Rex has no session root, so `root.lua` derives one per action: the focused
block's process cwd, then `git -C <cwd> rev-parse --show-toplevel` (the worktree in a
worktree), falling back to the cwd outside a repo. Nothing is stored. Ceiling: a pane
that `cd`s into another repo moves the root with it. Upgrade path: read the root from Rex
session metadata if Rex adds it.

![Task lifecycle and adopt: plan, execute, ctrl+a>t probes Sesh for the name and renames the session; close, then /project:done](diagrams/workspace-2.png)

**Adopt** (`task.lua`) gets the name from Sesh itself: it runs `sesh connect --background`
on the root, takes the one new session's label, destroys that probe session, and renames
the current one. Upgrade path: a name-only Sesh command.

## Restore

| Event | Live processes | Layout | Editor state | Claude conversation |
|---|---|---|---|---|
| Client (app) quit and reopen | kept (server is detached) | kept | kept | kept |
| Server restart | not kept | restored with labels | restored on nvim relaunch (persistence autoload) | `claude --resume <uuid>` via the Rex hook |
| Rex update (restarts the server; unconfirmed until AC-17) | not kept | restored | as server restart | as server restart |
| Reboot | not kept | from the snapshot, at next server start | as server restart | as server restart |

Resume trust: `resume.trust.claude.dir = ~/projects`; every other agent's rule is off.
There is no task→Claude-session binding: a new session resumes a task from its
engineer-claude checkpoint.

## Tests

`tests/workspace/check.zsh <case…>`. `scripts/verify.d/30-workspace.sh` runs the offline
cases (sandbox HOME render); the `live-*` cases need a running Rex and are run by hand,
and so do the timing budgets `bench` (AC-5) and `nvim-startup` (AC-11), which machine load
makes flaky.
