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

## Not debt

- A thing you would write differently today, that works and nobody touches. That is
  taste, and rewriting it costs more than it returns.
- A missing feature. That is a ticket.
- A single ugly function. That is a five-minute fix or it does not matter; either way it
  does not need a register entry.

Keep this list short enough that it is read. A debt register of forty items is a list
nobody opens, which is the same as not having written it.
