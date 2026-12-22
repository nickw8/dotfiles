#!/usr/bin/env bash
# MANAGED by claude-code-data-hub — edits are overwritten on upgrade.
#
# Documentation that cites a path which no longer exists is worse than none: an agent
# following it lands nowhere, or copies the wrong neighbouring file. This turns "keep the
# docs true" into a build failure.
set -uo pipefail
root="${VERIFY_ROOT:-$(cd "$(dirname "$0")/../.." && pwd)}"

if [ ! -f "$root/scripts/check-arch-docs.sh" ]; then
  echo "SKIP: scripts/check-arch-docs.sh is not installed in this repo"
  exit 0
fi

bash "$root/scripts/check-arch-docs.sh" "$root"
