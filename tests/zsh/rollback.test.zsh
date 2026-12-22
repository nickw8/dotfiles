#!/usr/bin/env zsh
# AC-20: a broken zsh config can't be applied. The run_before_ check aborts
# `chezmoi apply` and the target .zshrc is left as it was.
# Usage: zsh tests/zsh/rollback.test.zsh
source ${0:A:h}/lib.zsh

SB=$(mktemp -d "${TMPDIR:-/tmp}/zsh-rb.XXXXXX"); zshexit_functions+=(sb_cleanup)
sb_config $SB/chezmoi.toml

# copy_source NAME — sb_copy_source minus run_once_ scripts, which install software into
# the real HOME.
copy_source() { sb_copy_source $SB/$1 && rm -f $SB/$1/run_once_* }
apply_to() {  # source dest
  mkdir -p $2; print -r -- '# original' > $2/.zshrc
  chezmoi apply --source $1 --destination $2 --config $SB/chezmoi.toml \
    --persistent-state $SB/state-${2:t}.boltdb --no-tty --force >$SB/${2:t}.log 2>&1
}

# Control: the unmodified source applies, so the check is not failing everything.
copy_source good
apply_to $SB/good $SB/dest-good; assert_eq "clean source applies" 0 $?
assert_eq "clean source replaces .zshrc" "$(<$SB/good/dot_zshrc)" "$(<$SB/dest-good/.zshrc)"

copy_source bad
print -r -- 'if [[ ; then' >> $SB/bad/dot_zshrc
apply_to $SB/bad $SB/dest-bad; local rc=$?
if (( rc != 0 )); then ok "broken source: apply exits non-zero ($rc)"
else fail "broken source: apply exits non-zero" "exit 0"; fi
assert_match "abort comes from the zsh check" "*zsh-check:*" "$(<$SB/dest-bad.log)"
assert_eq "broken source: target .zshrc unchanged" "# original" "$(<$SB/dest-bad/.zshrc)"

# A render that fails only inside the check's sandbox (its destination is zsh-sb.*) must
# abort the apply too; otherwise the check parses no files and passes.
copy_source norender
print -r -- '{{ if contains "zsh-sb." .chezmoi.destDir }}{{ fail "sandbox render" }}{{ end }}' \
  > $SB/norender/dot_render-probe.tmpl
apply_to $SB/norender $SB/dest-norender; rc=$?
if (( rc != 0 )); then ok "sandbox render failure: apply exits non-zero ($rc)"
else fail "sandbox render failure: apply exits non-zero" "exit 0"; fi
assert_match "abort names the failed render" "*zsh-check: rendering the source failed*" \
  "$(<$SB/dest-norender.log)"
assert_eq "sandbox render failure: target .zshrc unchanged" "# original" \
  "$(<$SB/dest-norender/.zshrc)"

t_done
