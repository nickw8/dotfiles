#!/usr/bin/env bash
# Workspace config (Rex, Sesh, Neovim, Rex preferences, rollback docs): the offline cases of
# tests/workspace/check.zsh, each rendering the source into a sandbox HOME. The cases that
# need the rex CLI are skipped without it; the live-* cases need a running Rex app and are
# never run here (spec D-16). Nor are the timing budgets bench and nvim-startup: they
# depend on machine load, so they run by hand.
set -uo pipefail
root="${VERIFY_ROOT:-$(cd "$(dirname "$0")/../.." && pwd)}"

if ! command -v zsh >/dev/null; then
  echo "SKIP: zsh is not installed"
  exit 0
fi

cases=(discovery registry nvim nvim-preserve portability defaults docs rollback)
if command -v rex >/dev/null; then
  cases=(rex resume security "${cases[@]}")
else
  echo "SKIP: rex, resume, security (no rex CLI)"
fi

zsh "$root/tests/workspace/check.zsh" "${cases[@]}"
