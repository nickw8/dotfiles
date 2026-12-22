#!/usr/bin/env bash
# check-managed.sh — the offline half of drift detection.
#
# MANAGED by claude-code-data-hub — edits are overwritten on upgrade.
#
# Reports three of the six states, the three a repo can establish on its own:
#
#   missing           .claude/managed.json records the artifact, the file is not there
#   locally-modified  the file's hash != the canonical hash recorded for its version
#   satisfied         the manifest declares a check of the repo's own holds the rule
#
# The other three — current, outdated, unmanaged-divergent — need the template registry,
# which lives in data-hub. `/project:init --audit` reports those. This script deliberately
# does not guess at them: an answer that needs a registry it cannot see would be a guess.
#
# It is exact, not approximate. The manifest stores the *canonical* hash for the version
# it installed, and a template's (identity, version) maps to exactly one byte
# representation — so comparing against the stored hash is the same comparison data-hub
# would make.
#
# Scaffolded artifacts are checked for existence only. Their contents are the repo's and
# are expected to diverge; hashing them would report every repo as modified.
#
# A `satisfied-by` artifact is checked for the opposite: the repo meets the template's rule
# with a check of its own, so the file must NOT be there and `by` must name what holds the
# rule instead. Both directions matter — an installed file beside the declaration means two
# things claim one rule, and a declaration naming nothing is a decline with no content.
#
# Requires python3 for JSON only. If that is a problem in your CI image, say so rather
# than letting the stage skip — a check that quietly does not run is worse than no check.
#
# usage: check-managed.sh [repo-root]      (default: git root of $PWD, else .)
#        check-managed.sh -h|--help        this text on stdout, exit 0
# exit:  0 clean, no manifest or --help · 1 findings · 2 usage
set -uo pipefail

case "${1:-}" in
  -h|--help) grep '^#' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
esac

root="${1:-$(git rev-parse --show-toplevel 2>/dev/null || printf '.')}"
[ -d "$root" ] || { printf 'error: not a directory: %s\n' "$root" >&2; exit 2; }
root="$(cd "$root" && pwd)"

manifest="$root/.claude/managed.json"
if [ ! -f "$manifest" ]; then
  echo "SKIP: no .claude/managed.json — nothing in this repo is managed yet"
  exit 0
fi

# Windows has no real python3 — the name is the Microsoft Store stub — so probe by running.
py=python3
"$py" -c '' >/dev/null 2>&1 || py=python
if ! "$py" -c '' >/dev/null 2>&1; then
  echo "FAIL: python3 (or python) is required to read .claude/managed.json"
  exit 1
fi

"$py" - "$root" "$manifest" <<'PY'
import hashlib, json, sys
from pathlib import Path

root, manifest = Path(sys.argv[1]), Path(sys.argv[2])

try:
    data = json.loads(manifest.read_text(encoding="utf-8"))
except (OSError, ValueError) as exc:
    print(f"FAIL: .claude/managed.json does not parse ({exc})")
    sys.exit(1)

artifacts = data.get("artifacts") or {}
if not artifacts:
    print("SKIP: .claude/managed.json records no artifacts")
    sys.exit(0)

findings, checked = [], 0
for rel, entry in sorted(artifacts.items()):
    path = root / rel
    klass = entry.get("class", "managed")

    if klass == "satisfied-by":
        by = entry.get("by")
        if not by:
            findings.append(f"{rel}: satisfied-by records no `by` — nothing names the rule's holder")
        elif path.exists():
            findings.append(
                f"{rel}: satisfied by {by}, but the file is installed too — "
                f"two things claim one rule. Remove one"
            )
        else:
            checked += 1
        continue

    if not path.exists():
        findings.append(f"{rel}: missing — recorded in the manifest, not on disk")
        continue

    if klass != "managed":
        checked += 1
        continue

    recorded = entry.get("sha256")
    if not recorded:
        findings.append(f"{rel}: managed but the manifest records no sha256 — nothing to compare against")
        continue

    checked += 1
    actual = hashlib.sha256(path.read_bytes()).hexdigest()
    if actual != recorded:
        version = entry.get("version", "?")
        findings.append(
            f"{rel}: locally-modified — v{version} should hash to {recorded[:12]}…, "
            f"found {actual[:12]}…. Nothing will overwrite it; reconcile explicitly "
            f"(accept upstream, keep local as a recorded exemption, or upstream the change)"
        )

for line in findings:
    print(f"FAIL: {line}")
if findings:
    print(f"=== {len(findings)} finding(s) across {len(artifacts)} managed artifact(s) ===")
    sys.exit(1)

print(f"PASS: {checked} managed artifact(s) match their recorded canonical hash")
PY
