# Invariants

<!-- SCAFFOLDED by claude-code-data-hub. The schema is ours; the contents are yours.
     Nothing upstream rewrites this file. Delete this comment once you have filled it in. -->

Every rule here holds after any change, and every one of them **fails a check when broken** —
the rule and its enforcement are the same line. This page is the index of what is
machine-enforced, so an agent can tell a rule that will stop a merge from advice that will not.

It states no rule of its own. Each row points at the check that owns the rule and, where a
genuine exception exists, the allowlist that records it. Change the rule by changing the check.

Run them all with the repo's one verification entry point. CI runs the same command, so a green
local run and a green pipeline mean the same thing.

## Adding an exception

An allowlist entry is the only sanctioned way past a check, and every entry carries **why** — a
bare entry with no reason is the thing these lists exist to prevent. If the exception is
permanent and general it belongs in [do-not-copy.md](do-not-copy.md); if it is a decision not
yet made, [debt.md](debt.md).

## The rules

One table per group, and a group earns a heading once it has three rows. Name the check
precisely enough to run it: a test class, a script plus its stage, a hook file.

| Invariant | Enforced by | Exception list |
|---|---|---|
| *the rule, in one line, as a statement that is true* | *the check that fails when it stops being true* | *the named allowlist, or —* |

## Example, replace me

| Invariant | Enforced by | Exception list |
|---|---|---|
| Money crosses every boundary as integer minor units, never a float | `tests/unit/test_money.py::test_no_float_amount_crosses_a_boundary` | `FLOAT_AMOUNT_EXEMPT` |

---

A rule with nothing to run is not an invariant yet — it is advice, and advice lives in the
entry file or a pattern doc. Write the check first, then index it here. An invariants page that
lists intentions teaches every later reader to skim the rest.
