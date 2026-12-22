# Do not copy

<!-- SCAFFOLDED by claude-code-data-hub. The schema is ours; the contents are yours.
     Nothing upstream rewrites this file. Delete this comment once you have filled it in. -->

Patterns that exist in this codebase and should not spread. Tolerated, not canonical.

Every codebase teaches by example, and an agent or a new engineer learns the local style
by reading whatever is nearest. Without this file the oldest code — which is usually the
worst code — is the most-copied code, because it is the most abundant.

## The shape

One heading per pattern. Under it: what it looks like, why it is still here, and what to
write instead. The "why it is still here" line is not optional — a pattern listed with no
reason reads as an oversight, and someone will helpfully "fix" it in a diff that touches
four hundred files.

## Example, replace me

### Hand-rolled retry loops

Written before the shared client existed, and they differ subtly: some retry on timeouts
only, one retries on every exception including auth failures, and none of them cap the
total wait. They stay because replacing one changes its failure behaviour under load, and
that is a change worth making on purpose rather than in passing.

Instead: the shared client's retry policy. New code has no reason to write a loop.

---

The counterpart to this file is the golden paths index — the canonical example per
concern. This file says what not to imitate; that one says what to imitate instead. Both
are needed: told only what to avoid, a reader still copies the nearest thing.
