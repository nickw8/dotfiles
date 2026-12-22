#!/usr/bin/env bash
# scripts/lib/verify-core.sh — stage discovery, ordering, selection and reporting.
#
# MANAGED by claude-code-data-hub. Edits here are overwritten on upgrade; the composition
# point is the scripts/verify.d/ directory, and every file in it has exactly one owner.
# Extend by adding a stage, never by editing this file.
#
# Stage contract
#   * scripts/verify.d/NN-<name>.sh, executed with bash. Stages run concurrently and their
#     output is reported in NN order once all finish, so a stage must not depend on another
#     stage's side effects. VERIFY_JOBS=1 runs them one at a time, streaming
#   * exit 0 = pass, anything else = fail. Every stage runs even after one fails, so one
#     pass reports every problem rather than only the first
#   * a stage whose second line is `# stage: slow` is skipped by --fast
#   * stdout is indented under the stage header; a passing stage should be quiet-ish
#
# Sourced, not executed: scripts/verify calls verify_main "$@".

VERIFY_CORE_VERSION=2

verify_stage_dir() { printf '%s/scripts/verify.d' "$1"; }

verify_is_slow() {  # verify_is_slow <stage-file>
  head -5 "$1" 2>/dev/null | grep -q '^# stage: slow$'
}

# A stage matches a selector when the selector is a substring of its name (10-docs.sh
# matches "docs"). Substring rather than exact so `verify docs` keeps working when a
# stage is renumbered.
verify_selected() {  # verify_selected <stage-name> <selectors...>
  local name="$1"; shift
  [ "$#" -eq 0 ] && return 0
  local sel
  for sel in "$@"; do
    case "$name" in *"$sel"*) return 0 ;; esac
  done
  return 1
}

verify_main() {
  local root fast=0 list=0 selectors=() arg
  root="${VERIFY_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"

  for arg in "$@"; do
    case "$arg" in
      --fast)    fast=1 ;;
      --list)    list=1 ;;
      -h|--help) grep '^#' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; return 2 ;;
      -*)        printf 'unknown option: %s\n' "$arg" >&2; return 2 ;;
      *)         selectors+=( "$arg" ) ;;
    esac
  done

  local dir; dir="$(verify_stage_dir "$root")"
  if [ ! -d "$dir" ]; then
    printf 'verify: no scripts/verify.d/ — nothing to run, which is not the same as passing\n' >&2
    return 1
  fi

  local stages=() f
  for f in "$dir"/*.sh; do
    [ -f "$f" ] || continue
    stages+=( "$f" )
  done
  if [ "${#stages[@]}" -eq 0 ]; then
    printf 'verify: scripts/verify.d/ is empty — nothing to run, which is not the same as passing\n' >&2
    return 1
  fi

  local failed="" ran=0 name i=0 logs plan=()
  logs="$(mktemp -d)"
  for f in "${stages[@]}"; do
    i=$((i + 1))
    name="$(basename "$f" .sh)"
    verify_selected "$name" ${selectors[@]+"${selectors[@]}"} || continue
    if [ "$fast" -eq 1 ] && verify_is_slow "$f"; then
      plan+=( "skip:$name" )
      continue
    fi
    ran=$((ran + 1))
    plan+=( "$i:$name" )
    [ "$list" -eq 1 ] && continue
    if [ "${VERIFY_JOBS:-}" = 1 ]; then
      printf '\n=== %s ===\n' "$name"
      VERIFY_ROOT="$root" bash "$f" 2>&1 | sed 's/^/  /'
      # PIPESTATUS, not $?: the sed above is the last command in the pipeline.
      echo "${PIPESTATUS[0]}" > "$logs/$i.rc"
    else
      # Background, one log and exit-code file per stage; `wait` below, not `wait -n`,
      # which bash 3.2 (macOS) lacks.
      { VERIFY_ROOT="$root" bash "$f" > "$logs/$i.out" 2>&1; echo "$?" > "$logs/$i.rc"; } &
    fi
  done
  wait

  local entry id
  for entry in ${plan[@]+"${plan[@]}"}; do
    id="${entry%%:*}"; name="${entry#*:}"
    if [ "$id" = skip ]; then
      printf '\n=== %s (skipped: --fast) ===\n' "$name"
      continue
    fi
    if [ "$list" -eq 1 ]; then printf '%s\n' "$name"; continue; fi
    if [ -f "$logs/$id.out" ]; then
      printf '\n=== %s ===\n' "$name"
      sed 's/^/  /' "$logs/$id.out"
    fi
    [ "$(cat "$logs/$id.rc" 2>/dev/null)" = 0 ] || failed="$failed $name"
  done
  rm -rf "$logs"

  [ "$list" -eq 1 ] && return 0

  if [ "$ran" -eq 0 ]; then
    printf '\nverify: no stage matched %s — a selector that matches nothing is a typo, not a pass\n' \
      "${selectors[*]}" >&2
    return 1
  fi

  printf '\n'
  if [ -z "$failed" ]; then
    printf 'verify: PASS (%s stage(s))\n' "$ran"
    return 0
  fi
  printf 'verify: FAIL —%s\n' "$failed"
  return 1
}
