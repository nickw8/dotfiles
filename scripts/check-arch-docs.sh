#!/usr/bin/env bash
# check-arch-docs.sh — fitness function for the hardening documentation itself.
#
# Installed INTO a target repo (usually scripts/check-arch-docs.sh, called by
# scripts/verify) by /arch-determinism --enforce. Stack-agnostic: it is the one check the
# skill can add to any repo regardless of language, and it guards the artifacts the rest
# of the hardening depends on.
#
# Documentation that cites a path which no longer exists is worse than no documentation:
# an agent following it lands nowhere, or worse, copies the wrong neighbouring file. This
# turns "keep the docs true" from a discipline into a build failure.
#
# Scope — the instruction surface an agent reads: AGENTS.md, ARCHITECTURE.md, CLAUDE.md,
# README.md, CONTEXT.md, docs/*.md, docs/{architecture,patterns,domain,adr,agents}/, and
# .claude/rules/. Stale guidance outside the hardening docs misleads an agent just as well.
#
# Checks:
#   1. Every relative markdown link in the hardening docs resolves.
#   2. Every backticked token that is unambiguously a repo file path exists — it has a
#      directory part, its basename carries an extension, and its first segment is a real
#      entry at the repo root. Anything else is prose and is left alone.
#   3. When docs/patterns/index.yml exists — the canonical-pattern index:
#        - every doc:/example: value exists
#        - every status: is canonical|transitional|legacy
#        - no canonical example is also listed in docs/architecture/debt.md
#          (a path cannot be both the thing to copy and the thing not to copy)
#        - every docs/patterns/*.md has an index row
#   4. When an agent-entry-support.yml exists — the entry-file capability table:
#        - used_here / native_agents_md carry a legal value
#        - needs_compat_file matches its derivation, not someone's opinion
#        - needs_compat_file: yes → compat_file exists and holds exactly compat_form
#        - needs_compat_file: no  → compat_file does NOT exist
#      Both directions, because the expensive half is the vendor file nobody needed.
#   5. Floor: hardening docs present but zero citations extracted = the scan broke.
#
# Deliberately NOT checked: bare tokens with no extension (`src/api`, `feat/fix`),
# home-relative or absolute paths (`~/.claude/settings.json`), and anything rooted at a
# segment the repo does not have. They are indistinguishable from prose, so they are
# ignored rather than guessed at. A noisy check gets disabled, which is worse than no
# check.
#
# Escape hatch: `.arch-docs-ignore` at the repo root (or in docs/), one literal token per
# line, `#` comments allowed. For the genuine exceptions — a build artifact cited before
# it exists, a deliberately fictional example path in an ADR.
#
# usage: check-arch-docs.sh [repo-root]      (default: git root of $PWD, else .)
# exit:  0 clean · 1 findings · 2 usage
set -uo pipefail

case "${1:-}" in
  -h|--help) grep '^#' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac

root="${1:-$(git rev-parse --show-toplevel 2>/dev/null || printf '.')}"
[ -d "$root" ] || { printf 'error: not a directory: %s\n' "$root" >&2; exit 2; }
root="$(cd "$root" && pwd)"

FAIL=0
CITES=0
report() { FAIL=$((FAIL + 1)); printf '  FAIL: %s\n' "$1"; }

# --- collect the hardening docs ------------------------------------------------------
docs=()
for f in AGENTS.md ARCHITECTURE.md CLAUDE.md README.md CONTEXT.md; do
  [ -f "$root/$f" ] && docs+=( "$root/$f" )
done
while IFS= read -r -d '' f; do docs+=( "$f" ); done < <(
  find "$root/docs/architecture" "$root/docs/patterns" "$root/docs/domain" "$root/docs/adr" \
    "$root/docs/agents" "$root/.claude/rules" \
    -type f -name '*.md' -print0 2>/dev/null
)
for f in "$root"/docs/*.md; do
  [ -f "$f" ] && docs+=( "$f" )
done

if [ "${#docs[@]}" -eq 0 ]; then
  echo "  SKIP: no hardening docs found under $root"
  exit 0
fi

# Exemptions: literal tokens the repo has declared not-a-broken-path.
IGNORE=()
for ig in "$root/.arch-docs-ignore" "$root/docs/.arch-docs-ignore"; do
  [ -f "$ig" ] && while read -r line; do
    line="${line%%#*}"; line="${line// /}"
    [ -n "$line" ] && IGNORE+=( "$line" )
  done < "$ig"
done
is_ignored() {
  local i
  for i in ${IGNORE[@]+"${IGNORE[@]}"}; do [ "$i" = "$1" ] && return 0; done
  return 1
}

# is_placeholder <token> — template text, a glob, a URL, a shell expansion, or a path
# outside the repo: not a citation this check can verify.
is_placeholder() {
  case "$1" in
    http*|mailto:*|'#'*|'~'*|'/'*|'!'*) return 0 ;;
    *'<'*|*'>'*|*'*'*|*'?'*|*'{'*|*'$'*|*' '*|*'|'*|*'…'*) return 0 ;;
    *) is_ignored "$1" ;;
  esac
}

# is_repo_path <token> — a directory part, an extension on the basename, and a first
# segment that actually exists at the root. All three, or it is prose.
is_repo_path() {
  local t="$1" base="${1##*/}" first="${1%%/*}"
  case "$t" in */*) ;; *) return 1 ;; esac
  case "$base" in ?*.[a-zA-Z0-9]*) ;; *) return 1 ;; esac
  [ -e "$root/$first" ]
}

# --- 1. relative markdown links ------------------------------------------------------
# A link is unambiguously a link: resolve it relative to the citing doc's directory.
for doc in "${docs[@]}"; do
  dir="$(dirname "$doc")"
  while read -r target; do
    [ -z "$target" ] && continue
    is_placeholder "$target" && continue
    target="${target%%#*}"                      # drop the anchor
    [ -z "$target" ] && continue                # pure in-page anchor
    CITES=$((CITES + 1))
    [ -e "$dir/$target" ] || [ -e "$root/$target" ] \
      || report "${doc#"$root"/} links to '$target' — no such file"
  done < <(grep -oE '\]\([^)]+\)' "$doc" 2>/dev/null | sed 's/^](//; s/)$//')
done

# --- 2. backticked paths with an extension -------------------------------------------
for doc in "${docs[@]}"; do
  # shellcheck disable=SC2016  # the backticks below are markdown, not a subshell
  while read -r token; do
    [ -z "$token" ] && continue
    token="${token%:[0-9]*}"                     # trim a path:line suffix
    token="${token%%::*}"                        # trim a pytest node id suffix
    is_placeholder "$token" && continue
    is_repo_path "$token" || continue
    CITES=$((CITES + 1))
    [ -e "$root/$token" ] \
      || report "${doc#"$root"/} cites \`$token\` — no such file"
  done < <(grep -oE '`[^`]+`' "$doc" 2>/dev/null | tr -d '`')
done

# --- 3. the canonical-pattern index --------------------------------------------------
index="$root/docs/patterns/index.yml"
if [ -f "$index" ]; then
  # Line-based on purpose: a target repo may not have yq installed, and the index is
  # flat by design (one row per canonical example).
  while read -r key value; do
    value="${value%\"}"; value="${value#\"}"
    case "$key" in
      doc:|example:)
        CITES=$((CITES + 1))
        [ -e "$root/$value" ] || report "docs/patterns/index.yml: $key $value — no such file"
        ;;
      status:)
        case "$value" in
          canonical|transitional|legacy) ;;
          *) report "docs/patterns/index.yml: status '$value' — expected canonical|transitional|legacy" ;;
        esac
        ;;
    esac
  done < <(sed 's/#.*//' "$index" | grep -oE '^[[:space:]]*-?[[:space:]]*(doc|example|status):[[:space:]]*[^[:space:]]+' \
            | sed 's/^[[:space:]]*-\{0,1\}[[:space:]]*//')

  # A canonical example must not also appear in the debt list.
  debt="$root/docs/architecture/debt.md"
  if [ -f "$debt" ]; then
    while read -r ex; do
      grep -qF -- "$ex" "$debt" 2>/dev/null \
        && report "docs/patterns/index.yml: '$ex' is a canonical example but is also named in docs/architecture/debt.md"
    done < <(awk '/^[[:space:]]*-?[[:space:]]*example:/ {print $NF}' "$index" | tr -d '"')
  fi

  # Every pattern doc is indexed, or it is a doc nothing points at.
  while IFS= read -r -d '' p; do
    rel="${p#"$root"/}"
    case "$(basename "$p")" in README.md|index.md) continue ;; esac
    grep -qF -- "$rel" "$index" \
      || report "$rel has no row in docs/patterns/index.yml — an unindexed pattern is undiscoverable"
  done < <(find "$root/docs/patterns" -maxdepth 1 -type f -name '*.md' -print0 2>/dev/null)
fi

# --- 4. the entry-file capability table ----------------------------------------------
# One physical instruction source whenever the tool allows it. The table records which
# tools can do that; this enforces what the table says, in both directions — a missing
# pointer file breaks a tool we use, and a vendor file for a tool nobody runs is an
# instruction source with no reader and its own drift.
entry_table=""
for cand in "$root/docs/architecture/agent-entry-support.yml" \
            "$root/plugins/project/references/agent-entry-support.yml"; do
  [ -f "$cand" ] && { entry_table="$cand"; break; }
done

if [ -n "$entry_table" ]; then
  rows=0
  while IFS='|' read -r tool used native needs cfile cform; do
    [ -n "$tool" ] || continue
    rows=$((rows + 1))
    rel="${entry_table#"$root"/}"

    case "$used" in
      yes|no|unconfirmed) ;;
      *) report "$rel: $tool used_here '$used' — expected yes|no|unconfirmed" ;;
    esac
    case "$native" in
      yes|no|unverified) ;;
      *) report "$rel: $tool native_agents_md '$native' — expected yes|no|unverified" ;;
    esac

    # needs_compat_file is derived. Storing it is a convenience for the reader; the
    # formula is the authority, so a hand-edited disagreement is a finding.
    if [ "$used" = "yes" ] && [ "$native" != "yes" ]; then derived=yes; else derived=no; fi
    [ "$needs" = "$derived" ] \
      || report "$rel: $tool needs_compat_file is '$needs' but derives to '$derived' (used_here=$used, native_agents_md=$native)"

    [ -n "$cfile" ] || continue
    CITES=$((CITES + 1))
    if [ "$derived" = "yes" ]; then
      if [ ! -f "$root/$cfile" ]; then
        report "$rel: $tool needs $cfile and it is missing — that tool reads no instructions here"
      elif [ "$(cat "$root/$cfile")" != "$cform" ]; then
        report "$rel: $cfile is not the pointer $tool needs (expected exactly '$cform'). Content of its own belongs in AGENTS.md — hand it to /context-audit, do not clobber it"
      fi
    elif [ -e "$root/$cfile" ]; then
      report "$rel: $cfile exists but $tool needs no compatibility file (used_here=$used, native_agents_md=$native) — a second instruction source nothing reads"
    fi
  done < <(sed 's/^[[:space:]]*#.*//' "$entry_table" | awk '
    function val(s) {
      sub(/^[[:space:]]*-?[[:space:]]*[a-z_]+:[[:space:]]*/, "", s)
      sub(/[[:space:]]+$/, "", s)
      gsub(/^"|"$/, "", s)
      return s
    }
    function emit() { printf "%s|%s|%s|%s|%s|%s\n", tool, used, nat, needs, cf, form }
    /^[[:space:]]*-[[:space:]]*tool:/      { if (tool != "") emit(); tool = val($0); used = nat = needs = cf = form = ""; next }
    tool == ""                             { next }
    /^[[:space:]]*used_here:/              { used  = val($0); next }
    /^[[:space:]]*native_agents_md:/       { nat   = val($0); next }
    /^[[:space:]]*needs_compat_file:/      { needs = val($0); next }
    /^[[:space:]]*compat_file:/            { cf    = val($0); next }
    /^[[:space:]]*compat_form:/            { form  = val($0); next }
    END                                    { if (tool != "") emit() }
  ')

  [ "$rows" -gt 0 ] \
    || report "${entry_table#"$root"/} has no tool rows — a capability table that lists nothing enforces nothing"
fi

# --- 5. floor ------------------------------------------------------------------------
# Break the extraction above and every check silently passes. A doc set that cites
# nothing at all did not pass, it did not run.
if [ "$CITES" -eq 0 ]; then
  printf '  FAIL: %s hardening doc(s) found but no citation extracted — the scan broke\n' "${#docs[@]}"
  exit 1
fi

if [ "$FAIL" -eq 0 ]; then
  printf '  PASS: %s citations across %s hardening docs all resolve\n' "$CITES" "${#docs[@]}"
  exit 0
fi
printf '  === %s finding(s) across %s hardening docs ===\n' "$FAIL" "${#docs[@]}"
exit 1
