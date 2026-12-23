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
| a generator line in `dot_local/bin/executable_dotfiles-refresh-shell-assets` (zoxide, atuin, carapace, mise) | the Nushell autoload file it also writes (`~/.config/nushell/autoload/<tool>.nu`); Nushell sources every file there, so a dropped or renamed line silently drops the integration | `tests/zsh/assets.test.zsh nu` |
| the `# >>> mise (managed by claude-code-data-hub setup-engineer) >>>` block in `dot_zshenv` | nothing here: the setup-engineer in claude-code-data-hub rewrites everything between the markers. Keep the markers byte-identical, and put local changes outside them | `nothing here can see` |
| a zsh file `.zshrc` sources, or a new one | `docs/architecture/zsh-startup.md` (sequence and matrices). A new file outside `dot_config/zsh/` or `guards/` also needs adding to the hash list in `.chezmoiscripts/run_onchange_after_20-zsh-zcompile.sh.tmpl` | `tests/zsh/docs.test.zsh`; the zcompile hash list: `review` |
| engineer-claude's task worktree path (`<main>/.claude/worktrees/<task>`) or the Jira key in its folder name | `dot_config/sesh/executable_dirs` (the worktree glob) and the ticket `[[name_substitution]]` rules in `dot_config/sesh/sesh.toml.tmpl`; adopt (`dot_config/rex/task.lua`) refuses a cwd outside `.claude/worktrees/`. engineer-claude owns the path, so a change there lands without this repo seeing it (handoff `chezmoi/workspace-worktree-path_engineer-claude.md`) | `nothing here can see` |
| the registry index table (`~/.claude/workspace/index.md`, written by `workspace.sh refresh` in the workspace skill): its header, column order or file path | `dot_config/sesh/sesh.toml.tmpl` reads Name, Aliases and Path by column position and `ws_registry` in `tests/workspace/check.zsh` stubs the table. A changed header or row fails `chezmoi apply`; a moved file silently renders no alias rules. The skill lives outside this repo | `zsh tests/workspace/check.zsh registry` (header and rows); the file path: `nothing here can see` |
| a prefix key in `dot_config/rex/keys.lua` or the Sesh keys in `dot_config/rex/init.lua` | the table in `docs/usage/rex.md` and the key list of the `rex` case in `tests/workspace/check.zsh` | `zsh tests/workspace/check.zsh rex` (the doc table: `review`) |

Delete a row the moment it stops being true; a checklist with one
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
