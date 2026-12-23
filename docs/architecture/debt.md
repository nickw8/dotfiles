# Architectural debt

<!-- SCAFFOLDED by claude-code-data-hub. The schema is ours; the contents are yours.
     Nothing upstream rewrites this file. Delete this comment once you have filled it in. -->

Known-wrong structure, written down so it stops being rediscovered.

Debt differs from [do-not-copy](do-not-copy.md) by what is owed. A do-not-copy pattern is
something to stop spreading; debt is something someone eventually has to pay off. A thing
can be both, and then it goes in both — cross-linked, not duplicated.

## The shape

| Debt | Cost of living with it | Cost of fixing it | Trigger |
|---|---|---|---|
| what is structurally wrong | what it costs per encounter | rough size, honestly | what makes it worth paying now |

The trigger column is the one that matters. "When we have time" is not a trigger, and an
entry without one is a complaint. A real trigger names an event: the next time this
service needs a second consumer, the next schema change to that table, the next outage
caused by it.

## Register

| Debt | Cost of living with it | Cost of fixing it | Trigger |
|---|---|---|---|
| Rex auto-update: Rex is unpinned (auto-update on, accepted risk). An update can break `~/.config/rex` or restart the server, ending running programs | a broken config is noticed at the next verify (`rex config check` in `30-workspace`) or by hand; recovery means reinstalling the last known-good build recorded in `docs/usage/rex.md` | small: turn off `SUAutomaticallyUpdate` in the preferences plist and upgrade by hand | a Rex update breaks the config, or Rex ships a pinnable install |
| Clipboard read access: terminal clipboard read is `allow` (accepted risk). Any program in a pane can read the clipboard without a prompt | a hostile or careless program, or a script run in a pane, sees whatever was copied, including secrets | one key in the preferences plist (`Workspace.terminalClipboardReadAccess`); programs that read the clipboard through the terminal then prompt or fail | a secret leaks through it, or a pane starts running untrusted code routinely |

## Not debt

- A thing you would write differently today, that works and nobody touches. That is
  taste, and rewriting it costs more than it returns.
- A missing feature. That is a ticket.
- A single ugly function. That is a five-minute fix or it does not matter; either way it
  does not need a register entry.

Keep this list short enough that it is read. A debt register of forty items is a list
nobody opens, which is the same as not having written it.
