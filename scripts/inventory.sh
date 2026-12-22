#!/usr/bin/env bash
# inventory.sh — deterministic, read-only inventory of a repo's determinism artifacts.
#
# MACHINE-ONLY OUTPUT. Consumed by the /arch-determinism skill (the AI), never read
# directly by a human — terse TSV (key<TAB>value), no banners, no padding. Writes
# nothing to disk; diagnostics go to stderr.
#
# `--json` renders the same facts as one JSON object, for a caller looping over repos
# rather than reading one. Same scan, same order, no extra keys: the repeatable keys
# become arrays — always present, empty when nothing matched, so a consumer tests a
# length instead of a key's existence — `sincecommits`/`sincefiles` become numbers, and
# each `hotspot` becomes `{"commits": n, "path": "..."}`. Pure awk, no jq: this runs in
# CI images that have neither jq nor data-hub installed.
#
# Complements deep-modules-kit/scripts/scan-repo.sh (languages, src/test dirs, build and
# test commands). This one answers only: which artifacts that constrain future changes
# already exist, and where does CI actually get its commands from.
#
# Keys (a key is absent when nothing is found; MISSING is emitted only for the fixed
# artifact slots, so a gap is visible rather than inferred from silence):
#   root        <abs path scanned>
#   entrydoc    AGENTS.md|CLAUDE.md|MISSING            (agent entry point)
#   archdoc     ARCHITECTURE.md|docs/architecture|MISSING
#   patterns    <dir>|MISSING                          (golden paths)
#   domain      <dir>|MISSING                          (glossary / invariants)
#   adr         <dir>|MISSING
#   debt        <file>|MISSING
#   verify      <file>|MISSING                         (single verification entry point)
#   archtest    <file>                                 (repeatable; likely fitness function)
#   ci          <file>                                 (repeatable; CI config)
#   scopedagent <file>                                 (repeatable; non-root AGENTS.md)
#   schema      <file>                                 (repeatable; openapi/proto/avro/jsonschema)
#
#   hardened    yes|partial|no    which mode applies: no/partial -> --assess, yes -> --audit
#
# Hardening baseline (git repos only; all four absent when no artifact was ever
# committed, which itself says the repo has never been hardened):
#   baseline      <sha>    last commit touching any artifact above
#   baselinedate  <iso>
#   sincecommits  <n>      commits since that baseline
#   sincefiles    <n>      files changed since that baseline
#
#   hotspot     "<n> <path>"   (repeatable, churn-ranked) files with the most commits in
#                              the last 12 months. Hardening pays where change happens;
#                              a finding in a file nobody touches is noise.
#
# usage: inventory.sh [--json] [path]      (path default: .)
set -euo pipefail

root="."
json=0
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) grep '^#' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    --json)    json=1 ;;
    -*)        printf 'error: unknown option: %s\n' "$1" >&2; exit 2 ;;
    *)         root="$1" ;;
  esac
  shift
done

[ -d "$root" ] || { printf 'error: not a directory: %s\n' "$root" >&2; exit 2; }
root="$(cd "$root" && pwd)"

readonly PRUNE=(
  -name .git -o -name node_modules -o -name .venv -o -name venv -o -name dist
  -o -name build -o -name obj -o -name target -o -name .terraform
  -o -name __pycache__ -o -name .next -o -name vendor -o -name .cache -o -name .scratch
)

emit() { printf '%s\t%s\n' "$1" "$2"; }
rel()  { printf '%s' "${1#"$root"/}"; }

# render: the only thing that knows about --json. The scan below always writes TSV and is
# piped through here, so there is one emitter and two renderings — a key can never appear
# in one format and not the other.
tsv_to_json() {
  awk -F'\t' '
    function esc(s) { gsub(/\\/, "\\\\", s); gsub(/"/, "\\\"", s); return s }
    BEGIN {
      split("archtest ci scopedagent schema", a, " ")
      for (i in a) { isarr[a[i]] = 1; arrorder[i] = a[i] }
      narr = 4
    }
    {
      k = $1; v = $2
      if (k == "hotspot") {
        n = v; sub(/ .*/, "", n)
        p = v; sub(/^[0-9]+ /, "", p)
        hot[++nhot] = sprintf("{\"commits\": %d, \"path\": \"%s\"}", n, esc(p))
      } else if (isarr[k]) {
        arr[k] = arr[k] (cnt[k]++ ? ", " : "") "\"" esc(v) "\""
      } else if (k == "sincecommits" || k == "sincefiles") {
        scalar[++nsc] = sprintf("\"%s\": %d", k, v)
      } else {
        scalar[++nsc] = sprintf("\"%s\": \"%s\"", k, esc(v))
      }
    }
    END {
      print "{"
      for (i = 1; i <= nsc; i++) printf "  %s,\n", scalar[i]
      for (i = 1; i <= narr; i++) printf "  \"%s\": [%s],\n", arrorder[i], arr[arrorder[i]]
      printf "  \"hotspot\": ["
      for (i = 1; i <= nhot; i++) printf "%s%s", (i > 1 ? ", " : ""), hot[i]
      print "]"
      print "}"
    }
  '
}

render() { if [ "$json" -eq 1 ]; then tsv_to_json; else cat; fi; }

{

# first_of <key> <path>... : emit the first path that exists, else MISSING.
first_of() {
  local key="$1"; shift
  local p
  for p in "$@"; do
    [ -e "$root/$p" ] && { emit "$key" "$p"; return; }
  done
  emit "$key" MISSING
}

# find_all <key> <maxdepth> <find-expr>... : emit one row per match, repo-relative.
find_all() {
  local key="$1" depth="$2"; shift 2
  local f
  while IFS= read -r -d '' f; do emit "$key" "$(rel "$f")"; done < <(
    find "$root" -maxdepth "$depth" \( "${PRUNE[@]}" \) -prune -o -type f \( "$@" \) -print0 2>/dev/null
  )
}

emit root "$root"

# --- fixed artifact slots ------------------------------------------------------------
first_of entrydoc AGENTS.md CLAUDE.md
first_of archdoc  ARCHITECTURE.md docs/architecture ARCHITECTURE docs/ARCHITECTURE.md
first_of patterns docs/patterns docs/golden-paths doc/patterns
first_of domain   docs/domain docs/glossary.md docs/domain.md
first_of adr      docs/adr doc/adr docs/decisions docs/architecture/decisions
first_of debt     docs/architecture/debt.md docs/debt.md DEBT.md
first_of verify   scripts/verify scripts/verify.sh scripts/check Makefile Taskfile.yml justfile

# --- hardened? ------------------------------------------------------------------------
# One row so the skill's own mode choice (--assess vs --audit) is a lookup, not a judgment
# call over a dozen rows — the skill that exists to remove coin flips should not open with
# one. Rule: the golden paths plus a map plus a way to verify means there is something to
# audit; one artifact or fewer means there is not.
any_of() { local p; for p in "$@"; do [ -e "$root/$p" ] && return 0; done; return 1; }
present=0
for slot in AGENTS.md ARCHITECTURE.md docs/patterns docs/domain docs/adr docs/architecture/debt.md; do
  [ -e "$root/$slot" ] && present=$((present + 1))
done
if any_of ARCHITECTURE.md docs/architecture && any_of docs/patterns docs/golden-paths \
   && any_of scripts/verify scripts/verify.sh Makefile Taskfile.yml justfile; then
  emit hardened yes
elif [ "$present" -le 1 ]; then
  emit hardened no
else
  emit hardened partial
fi

# --- repeatable rows -----------------------------------------------------------------
# Architecture/fitness tests: name-based, which is how every ecosystem spells them.
find_all archtest 6 \
  -iname '*archunit*' -o -iname '*arch_test*' -o -iname '*archtest*' \
  -o -iname 'test_architecture*' -o -iname '*architecture*test*' \
  -o -name '.importlinter' -o -name 'importlinter.ini' -o -name '.dependency-cruiser*'

find_all ci 3 \
  -name '.gitlab-ci.yml' -o -name 'azure-pipelines.yml' -o -name 'Jenkinsfile' \
  -o -path '*/.github/workflows/*.yml' -o -path '*/.github/workflows/*.yaml'

# Scoped AGENTS.md: the root one is already reported as entrydoc.
while IFS= read -r -d '' f; do
  [ "$f" = "$root/AGENTS.md" ] && continue
  emit scopedagent "$(rel "$f")"
done < <(find "$root" \( "${PRUNE[@]}" \) -prune -o -type f -name AGENTS.md -print0 2>/dev/null)

find_all schema 4 \
  -iname 'openapi*.yml' -o -iname 'openapi*.yaml' -o -iname 'openapi*.json' \
  -o -iname 'swagger*.y*ml' -o -name '*.proto' -o -name '*.avsc' \
  -o -iname '*.schema.json'

# --- hardening baseline --------------------------------------------------------------
# The /arch-determinism --audit mode needs "what changed since the repo was last
# hardened". No repo tags that moment, so approximate it: the newest commit that touched
# any hardening artifact. Pathspecs are literal-ish globs, passed whether or not the path
# exists — git ignores a pathspec matching nothing when others match, and the whole block
# is skipped when none do.
if git -C "$root" rev-parse --git-dir >/dev/null 2>&1; then
  baseline="$(git -C "$root" log -1 --format=%H -- \
    AGENTS.md ARCHITECTURE.md docs/architecture docs/patterns docs/domain docs/adr \
    scripts/verify 'tests/*rchitecture*' 2>/dev/null || true)"
  if [ -n "$baseline" ]; then
    emit baseline "$baseline"
    emit baselinedate "$(git -C "$root" log -1 --format=%cI "$baseline")"
    emit sincecommits "$(git -C "$root" rev-list --count "$baseline"..HEAD)"
    emit sincefiles "$(git -C "$root" diff --name-only "$baseline"..HEAD | grep -c . || true)"
  fi

  # Churn ranking. Deleted and renamed-away paths are dropped — a hot spot you cannot
  # open is not somewhere to look.
  while read -r n f; do
    [ -n "${f:-}" ] || continue
    [ -e "$root/$f" ] || continue
    emit hotspot "$n $f"
  done < <(
    git -C "$root" log --since='12 months ago' --format='' --name-only 2>/dev/null \
      | sed '/^$/d' | sort | uniq -c | sort -rn | head -20
  )
fi
} | render
