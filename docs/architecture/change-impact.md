# Change impact

<!-- SCAFFOLDED by claude-code-data-hub. The schema is ours; the contents are yours.
     Nothing upstream rewrites this file. Delete this comment once you have filled it in. -->

What else moves when you change a thing here. This file exists because the expensive
mistakes in a codebase are rarely the edit itself — they are the second place that had to
change with it and did not.

Each row is a trigger, its obligations, and **the check that catches you skipping them**.
Write one the first time a change surprises someone; that is the evidence the coupling is
real and not imagined. Keep it repo-specific — generic "update the docs and add a test"
advice is not coupling.

## If you change…

| …this | …then also | Enforced by |
|---|---|---|
| a shared config value | check every consumer — search the key, not the variable name | *a named test, or `review`* |
| a database column | the migration, the model, and anything that reads it by string name | *the check that fails* |
| a public route or event name | the callers you do not own, and how they will be told | `nothing here can see` |

Replace those with yours. Delete a row the moment it stops being true; a checklist with one
dead row gets skipped whole.

### The `Enforced by` column

It is the load-bearing one, and it takes one of four values:

| It says | What that means for the next change |
|---|---|
| a named test or check | nothing extra — the pipeline catches the omission |
| the verification command plus a stage | nothing extra, same reason |
| `review` | a human has to look. Say the impact in the merge request |
| `nothing here can see` | it reaches past this repo. Write the handoff and name it in the MR |

A row whose enforcement is `review` or `nothing here can see` is a candidate check, not a
finished one. Move it up the column when the check becomes cheap enough to write.

## Blast radius before the edit

For anything touching more than one file, find the callers before writing code, not after
the tests go red. Use the language server — definitions, references, implementations —
rather than text search, so a rename in a comment does not read as a call site and a
dynamic dispatch does not go missing.

A caller the trace finds that no row predicted is a **defect in this table**. Add the row in
the same merge request; that is how the table stops being a snapshot of the day it was
written.

## The thing that is easy to forget here

<!-- One paragraph. The coupling in this repo that has bitten the most people. If you do
     not have one yet, delete this section rather than inventing one. -->
