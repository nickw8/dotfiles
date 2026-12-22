#!/usr/bin/env bash
# MANAGED by claude-code-data-hub — edits are overwritten on upgrade.
#
# Drift in the managed artifacts themselves. Runs offline against .claude/managed.json, so
# it works in CI where data-hub is not installed — and it is exact rather than approximate,
# because a template's (identity, version) maps to exactly one canonical hash.
set -uo pipefail
root="${VERIFY_ROOT:-$(cd "$(dirname "$0")/../.." && pwd)}"

if [ ! -f "$root/scripts/check-managed.sh" ]; then
  echo "SKIP: scripts/check-managed.sh is not installed in this repo"
  exit 0
fi

bash "$root/scripts/check-managed.sh" "$root"
