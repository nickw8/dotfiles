# Issue tracker

Two trackers, split by **who owns the ticket** — not by what it is about.

| Ticket authored by | Lives in | Committed |
|---|---|---|
| A **human** (product, support, an engineer filing work) | Jira, project `EQ` | n/a — external |
| An **agent** (`/to-tickets`, `/to-spec`, `/triage`, `/project:plan`) | `.tasks/<slug>/` in this repo | no — gitignored |

The rule is one line: **never create a Jira issue for agent-generated work.** Jira is the
human backlog. An agent that decomposes a plan into slices writes those slices as task
directories, where they cost nothing, need no cleanup, and don't pollute a board people
plan sprints from. If a slice turns out to deserve a real ticket, say so and let the user
decide — then create it with `create-issue` after they confirm. The one sanctioned offer:
`/project:plan` §5 asks, for an Approved spec with no EQ key, whether to `/ticket-create`
one — created only on the user's yes.

## Human tickets — Jira

Atlassian Cloud, `equiscript` domain, project key **`EQ`**. There is no GitHub/GitLab
issue queue — the git remote is code + merge requests only. All calls go through the
`connection-atlassian` wrapper, which handles auth, the domain, endpoints and encoding:

```
~/.claude/commands/connection-atlassian/scripts/atlassian.sh <action> ...
```

Needs `jq`, `uv`, and your Atlassian credentials in the OS keychain
(`atlassian.sh login`, once per machine, in a terminal).

| Operation | Command |
|---|---|
| Read an issue | `atlassian.sh get-issue EQ-1234` (2nd arg `changelog` for history) |
| Read the discussion | `atlassian.sh get-comments EQ-1234` |
| List / search | `atlassian.sh search-issues 'project = EQ AND labels = "needs-triage" AND statusCategory != Done' 'key,summary,status,labels'` |
| Comment | `atlassian.sh add-comment EQ-1234 comment.md` (markdown, `@Name` mentions) |
| Add / remove a label | `atlassian.sh update-issue EQ-1234 '{"update":{"labels":[{"add":"ready-for-agent"}]}}'` |
| Create | `atlassian.sh create-issue '{"fields":{"project":{"key":"EQ"},"issuetype":{"name":"Task"},"summary":"...","description":<ADF>}}'` |
| Close | `atlassian.sh get-transitions EQ-1234`, then `atlassian.sh transition EQ-1234 Done` — comment the reason **first** |

Notes that bite:

- `update-issue` PUTs verbatim. Use `{"update":{"labels":[{"add":...}]}}`;
  `{"fields":{"labels":[...]}}` **replaces** the whole array.
- Descriptions are **ADF**, not markdown. Comments take a `.md` file, converted to ADF for
  you — never hand-build ADF for a comment.
- The transition **name is not the status name**. Run `get-transitions` when one fails.
- `search-issues` returns `*navigable` (large) unless you pass a field list as arg 2.

**Writes are outward changes.** `create-issue`, `update-issue`, `add-comment`,
`transition` modify a shared system other people work from. Echo the exact action and
target, get explicit confirmation, then run it. Reads (`get-*`, `search-*`) run freely.

## Agent tickets — `.tasks/`

One directory per unit of work, under the `/project:*` task contract:

```
.tasks/<slug>/
  spec.md        the contract — what "correct" means (Acceptance Criteria + Tasks)
  evidence.json  execution evidence, written by evidence.py; /mr-create quotes it
```

Status is a **bold prose field**, not YAML frontmatter, and the skills own it — never hand
-edit it. `validate-task-state.sh` rejects any other value.

- **Spec** (`spec.md`): `Draft → Approved` (`Revision Required` when execution finds drift)

Named by slug, never by ticket number — a task dir is not a Jira key.

When a skill breaks work into slices, each slice is one task directory. Blocking edges go
in the spec as prose ("Blocked by: `<slug>`"); there is no link graph to maintain. Triage
roles map to labels only on the Jira side — see `docs/agents/triage-labels.md`.

`.tasks/` is gitignored, so these are local working artifacts. A task commit
contains the code it produced and nothing from the task dir.

## When a skill says …

| The skill says | Do this |
|---|---|
| "publish to the issue tracker" | Write task directories under `.tasks/`. Only reach for Jira if the user asked for a real ticket. |
| "fetch the relevant ticket" | `atlassian.sh get-issue <KEY>` + `get-comments <KEY>` |
| "apply the `ready-for-agent` label" | Jira ticket → `update-issue`. Task dir → set the Status field via the `/project:*` skill. |
| "create a sub-issue / blocked-by edge" | Jira → the native `is blocked by` issue link. Task dir → a `Blocked by:` line in the spec. |

## MRs as a request surface

**No.** _(Set to `yes` if this repo treats external merge requests as feature requests;
`/triage` reads this flag.)_

## Cross-repo work: handoffs

A change here that **another repo has to react to** is neither a Jira ticket nor a task
dir — it is a handoff. Handoffs are not repo-local: they are shared through the
`agent-handoffs` GitLab project, one file per receiving repo
(`<TICKET>_<target-repo>.md` under `handoffs/<origin-repo>/`), cross-linked through
`siblings:`. "create a handoff to <repo>" writes and publishes one; in the receiving
repo, "implement the handoff for <ticket>" fetches that leg and starts it. A done
handoff moves to `archive/`. The `handoff` skill does all of it; see the global
`~/.claude/rules/handoffs.md`.
