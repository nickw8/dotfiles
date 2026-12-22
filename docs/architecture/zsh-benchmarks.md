# zsh benchmarks

Startup order, ownership and caches: [zsh-startup.md](zsh-startup.md).

Interactive zsh latency on macOS (arm64, zsh 5.9, mise 2026.12.10), measured before and after
the zsh-performance-architecture migration. Budgets and their sources live in spec D-12; this
file records what was measured.

## How to measure

```sh
zsh tests/zsh/bench.zsh            # report only
zsh tests/zsh/bench.zsh --check    # fail on budget miss, has_* = 0, or >20% regression
zsh tests/zsh/bench.zsh --record   # write medians to tests/zsh/bench-baseline.<os>
```

- zsh-bench (`~/.cache/zsh-bench`), 16 iterations, medians, run inside a git repo.
- hyperfine for `zsh -c true`.
- Always run in a sandbox HOME rendered from this source, never the real HOME.
- A run counts only when `has_compsys`, `has_syntax_highlighting`, `has_autosuggestions` and
  `has_git_prompt` are all 1, so the numbers can't be met by skipping initialization.

## Results (ms, median)

| config | first_prompt | first_command | command_lag | input_lag | `zsh -c true` |
|---|---|---|---|---|---|
| empty config (harness floor) | 12.5 | 12.6 | 0.07 | 0.5 | — |
| zsh-bench `diy++fsyh` reference, same plugins | — | 71 | 1.3 | — | — |
| before: Zinit turbo (live) | hangs: zsh-bench never detects readiness, 26 redraws after first prompt | | | | 5.6 |
| before: Zinit, all synchronous @ d431011 | 30.9 | 345.2 | 18.1 | 3.5 | 5.6 |
| after Task 5 @ f51daa7 | 19.0 | 205.7 | 11.5 | 4.35 | 3.9 |
| f51daa7 + `MISE_HOOK_ENV_CHPWD_ONLY=1` (8 iters) | 18.9 | 204.0 | 11.9 | 3.8 | 2.0 |
| after zcompile (D-17) @ 84e0ac9, recorded as `bench-baseline.darwin` | 19.7 | 199.0 | 11.1 | 4.35 | 2.1 |

The "before" rows are 8-iteration runs against a sandbox copy of the live config. The
"before: all synchronous" row is that config with `zinit wait` stripped, because the turbo
config can't be benchmarked.

## Budgets (D-12, re-baselined in R-4)

| metric | hard cap | aspirational target |
|---|---|---|
| first_prompt | 40 | 20 |
| first_command | 250 | 50 |
| command_lag | 14 | 15 |
| input_lag | 5 | 5 |
| `zsh -c true` | 8 | 8 |

Plus a regression gate: any metric more than 20% over `tests/zsh/bench-baseline.<os>` fails.

## Where first_command goes (@ f51daa7)

Found by bisection, cumulative truncation and zprof, in the sandbox.

| component | first_command | command_lag |
|---|---|---|
| machine floor (`diy++fsyh` reference) | ~71 | ~1.3 |
| `mise activate`: startup hook-env plus compdef stubs | ~40–55 | ~7 per precmd |
| `plugins.zsh`: fzf-tab, zoxide, atuin, OMZ git/sudo, fsh, autosuggestions | ~35–45 | — |
| `completion.zsh`: compinit over the full fpath, carapace | ~23 | — |
| `.p10k.zsh` segments beyond the reference | ~30 | ~2 |
| zcompile of plugins and config (D-17, adopted @ bca0599) | ~−7 | ~0 |

## Accepted debt

first_command settled at 199 ms once zcompile was adopted, not the ~190 ms forecast. That is above
zsh-bench's 150 ms perceptibility threshold, but the prompt itself draws in about 19 ms
(instant prompt). Runtime mise is the largest lever. Dropping it would cost per-directory mise
`[env]` and the mise completion stubs, so it is kept (spec D-7, D-12).

## Before the migration (other measurements @ d431011)

- compinit ran twice per start (243 ms in zprof), and the dump was rebuilt every time. The
  second call came from `mise hook-env`.
- Zinit's snippet loader cost 65 ms of self time, and 854 `compdef` calls cost 61 ms.
- `aws_sso_expiry` cost 20 ms per prompt render.

## Baseline (`tests/zsh/bench-baseline.darwin`)

Recorded with `bench.zsh --record` after zcompile, at 84e0ac9. `--check` fails any metric
more than 20% over it.

| metric | median (ms) | regression cap (ms) |
|---|---|---|
| first_prompt | 19.656 | 23.6 |
| first_command | 199.028 | 238.8 |
| command_lag | 11.133 | 13.4 |
| input_lag | 4.348 | 5.2 |
| `zsh -c true` | 2.138 | 2.6 |
