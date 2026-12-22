# Domain docs

How the engineering skills consume this repo's domain documentation.

## Before exploring, read these

- **`CONTEXT.md`** at the repo root — the glossary, and nothing else.
- **`CONTEXT-MAP.md`** at the root instead, if it exists: it points at one `CONTEXT.md`
  per context. Read the ones relevant to the topic.
- **`docs/adr/`** — the ADRs touching the area you're about to change.

If any of these don't exist, **proceed silently**. Don't flag their absence, don't offer
to create them upfront. `/domain-modeling` (reached via `/grill-with-docs` and
`/improve-codebase-architecture`) creates them lazily, at the moment a term or decision is
actually resolved.

## Layout

This repo is **single-context**: one `CONTEXT.md` and one `docs/adr/` at the root.

Switch to multi-context (a root `CONTEXT-MAP.md` pointing at per-package `CONTEXT.md`
files) only in a genuine monorepo, and only once the root file is lean — splitting a
bloated glossary just gives you several bloated glossaries.

## Use the glossary's vocabulary

When output names a domain concept — an issue title, a refactor proposal, a hypothesis, a
test name — use the term as `CONTEXT.md` defines it. Don't drift to a synonym the glossary
explicitly lists under _Avoid_.

A concept that isn't in the glossary is a signal: either you're inventing language the
project doesn't use (reconsider), or there's a real gap (note it for `/domain-modeling`).

## `CONTEXT.md` is a glossary

Terms and their meanings. Not a spec, not a design doc, not a running log of answers. The
common failure is treating "write to `CONTEXT.md`" as permission to persist everything the
user says; the file then grows into a second AGENTS.md nobody reads. It should get shorter
about as often as it gets longer.

## Flag ADR conflicts

If your output contradicts an existing ADR, say so rather than silently overriding it:

> _Contradicts ADR-0007 (event-sourced orders) — but worth reopening because…_
