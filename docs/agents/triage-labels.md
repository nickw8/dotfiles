# Triage labels

The engineering skills speak in five canonical triage **roles**. This file maps each role
to the label string this repo actually uses.

| Canonical role | Label here | Meaning |
|---|---|---|
| `needs-triage` | `needs-triage` | Nobody has evaluated this yet |
| `needs-info` | `needs-info` | Waiting on the reporter |
| `ready-for-agent` | `ready-for-agent` | Fully specified, an agent can take it unattended |
| `ready-for-human` | `ready-for-human` | Needs human judgment |
| `wontfix` | `wontfix` | Will not be actioned |

Edit the right-hand column if your project already uses other names — the point of the
mapping is that `/triage` applies **existing** labels instead of creating duplicates.

## These are Jira labels

The free-text `labels` field — not statuses, not components. No Jira admin needed; the
first `update-issue` that adds one creates it.

Triage state is **orthogonal to workflow status**. Never transition an issue just to mark
it triaged — add or remove a label:

```bash
atlassian.sh update-issue EQ-1234 '{"update":{"labels":[{"remove":"needs-triage"},{"add":"ready-for-agent"}]}}'
```

Query by role: `labels = "needs-triage" AND statusCategory != Done`.

## Agent-authored work has no labels

Only Jira tickets carry these. Work living in `.tasks/` (see
`docs/agents/issue-tracker.md`) tracks state through the spec/plan Status fields instead,
which the `/project:*` skills own. Don't invent a label file for it.
