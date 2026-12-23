#!/usr/bin/env zsh
# Run the whole tests/zsh suite, every case. Usage: zsh tests/zsh/run.zsh
# Exits non-zero if any test file fails. Benchmarks are not part of it: bench.zsh
# --check needs zsh-bench and a per-OS baseline (spec D-12).
local dir=${0:A:h} t
local -a failed
local -a suite=(
  "env.test.zsh env mise fresh-assets"
  "rollback.test.zsh"
  "guards.test.zsh"
  "startup.test.zsh guards autoload edit-propagation no-fetch zcompile"
  "completion.test.zsh compinit ownership"
  "widgets.test.zsh bindings history tab picker autosuggest"
  "prompt.test.zsh aws"
  "assets.test.zsh atomic nu"
  "docs.test.zsh"
  "usage-docs.test.zsh"
)
for t in $suite; do
  print -r -- "## $t"
  zsh $dir/${=t} || failed+=$t
done
if (( $#failed )); then
  print -rl -- "# FAILED:" "  "$^failed
  exit 1
fi
print -r -- "# all ${#suite} test files passed"
