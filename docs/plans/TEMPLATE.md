# <TICKET>: <one-line goal>

<!-- SCAFFOLDED by claude-code-data-hub. The schema is ours; the contents are yours.
     Copy this file to docs/plans/<TICKET>.md for any change that spans more than one MR
     or one session. Keep TEMPLATE.md itself unedited so the next copy starts clean. -->

**Status:** draft | active | blocked | done | abandoned
**Owner:** <who>
**Updated:** <YYYY-MM-DD>

An exec plan is committed so the next person — or the next agent session — resumes from
the file, not from memory. Update it in the same MR as the work it describes.

## Goal

What is true when this is done, in terms someone could check.

## Steps

| # | Step | MR / commit | Status |
|---|---|---|---|
| 1 | | | not started |

## Decisions

One line each, dated: what was decided, why, and what was rejected.

- <YYYY-MM-DD> — <decision>. Rejected: <alternative> because <reason>.

**Promote to an ADR** (`docs/adr/`) when a decision outlives this plan: it constrains
code after the ticket closes, a later change would have to argue against it, or another
repo depends on it. Replace the line here with a link to the ADR.

## Links

- Ticket: <URL>
- Spec / design: <path or URL>
- MRs: <URLs>
- Related plans or ADRs: <paths>

## Feedback loop

Every defect found while executing this plan gets a closing entry per
[the feedback loop](../architecture/feedback-loop.md): the regression test, constraint or
recipe row that stops it recurring.
