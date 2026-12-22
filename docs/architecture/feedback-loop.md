# Feedback loop: defect → guard

<!-- SCAFFOLDED by claude-code-data-hub. The schema is ours; the contents are yours.
     Nothing upstream rewrites this file. Add repo-specific guard kinds below the table. -->

A fixed defect that leaves nothing behind gets fixed again. Every `fix` MR closes the
loop with exactly one guard, picked by where the defect could have been caught earliest,
and cites it in the MR description.

## Pick the guard

| The defect was… | Leave behind | Where |
|---|---|---|
| wrong behavior a test could have shown | a regression test that fails on the old code | the repo's test suite |
| a rule that held by convention and broke | a constraint that fails the build — a test, a lint, a `verify` stage, a DB constraint | [invariants](invariants.md), with its `Enforced by` |
| copying the wrong example, or not knowing the right one | a row naming the canonical example | [golden paths](../patterns/index.yml) |
| an edit in one place that needed another | a coupling row | [change impact](change-impact.md) |
| a pattern that must stop spreading | an entry | [do-not-copy](do-not-copy.md) |

Prefer the earliest row that fits: a test beats a constraint only when the rule is about
one behavior, and anything machine-checked beats a doc row.

## No guard

Say so in the MR with the reason — a one-off data issue, an external outage, a guard that
would cost more than the defect. "None" without a reason is not an answer.

## Where it escaped

Name the stage that found the defect and the earlier one that could have: `implementation`
(an AC check or the author), `gate` (verify or the fresh-context review), `after MR`
(a reviewer or CI), `after merge`. The guard goes where the miss was, not where it surfaced.

## In the MR

Under **Evidence**:

```
Feedback loop: <guard kind> — <path or test name>   (or: none — <reason>)
Found at: implementation | gate | after MR | after merge · Missed by: <earlier stage> | none
```
