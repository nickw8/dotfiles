#!/usr/bin/env zsh
# Pre-apply check (spec D-13), run by .chezmoiscripts/run_before_10-zsh-check.sh.tmpl:
# render this source into a sandbox, parse every zsh file, then start the shells.
# Any failure exits non-zero, which aborts `chezmoi apply` before a file is written.
source ${0:A:h}/lib.zsh

if ! sb_render >/dev/null; then
  print -u2 "zsh-check: rendering the source failed"; exit 1
fi

for f in $(sb_zsh_files); do
  zsh_parse $f 2>&1 || fail "parse ${f#$SB_HOME/}"
done
sb_zsh -- -c true 2>&1    || fail "zsh -c true"
sb_zsh -- -l -c true 2>&1 || fail "zsh -l -c true"

if (( T_FAILS )); then
  print -u2 "zsh-check: $T_FAILS failure(s); chezmoi apply aborted (emergency shell: /bin/zsh -f)"
  exit 1
fi
