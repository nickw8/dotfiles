#!/usr/bin/env zsh
# Interactive startup in the sandbox. Usage: zsh tests/zsh/startup.test.zsh [case...]
#   guards           — AC-3: guard functions exist on the first command
#   edit-propagation — AC-11: a config edit applies to the next shell, no cache refresh
#   no-fetch         — AC-12: pinned plugins; a warm start runs no git/curl/wget/zcompile
#   zcompile         — AC-25: apply-time zcompile covers every sourced file; its hash
#                      follows pins and sources; AC-11 and AC-12 still hold
source ${0:A:h}/lib.zsh
sb_render >/dev/null

case_guards() {
  local out t
  out=$(sb_zsh -- -i -c 'whence -w kubectl terraform liquibase ku' 2>/dev/null)
  for t in kubectl terraform liquibase ku; do
    assert_match "first command: $t is the guard function" "*$t: function*" "$out"
  done
}

case_edit-propagation() {
  # zsh prefers a .zwc whose mtime is not older, in whole seconds: edit in a later second,
  # as a hand edit after `chezmoi apply` is.
  [[ -e $SB_HOME/.config/zsh/aliases.zsh.zwc ]] && sleep 1
  print -r -- 'alias zz_probe=true' >> $SB_HOME/.config/zsh/aliases.zsh
  assert_eq "aliases.zsh edit reaches the next shell" "zz_probe=true" \
    "$(sb_zsh -- -i -c 'alias zz_probe' 2>/dev/null)"
}

case_no-fetch() {
  local ext=$REPO/.chezmoiexternal.toml urls trace hits
  urls=(${(f)"$(sed -n 's/^url = "\(.*\)"$/\1/p' $ext 2>/dev/null)"})
  if (( ${#urls} )) && [[ -z ${(M)urls:#^*/[0-9a-f](#c40).tar.gz} ]]; then
    ok "every external is pinned to a 40-char SHA (${#urls} urls)"
  else fail "every external is pinned to a 40-char SHA" "urls=[${(j:, :)urls}]"; fi

  hits=$(grep -rl zinit $REPO/dot_zshrc $REPO/dot_config/zsh 2>/dev/null)
  assert_eq "no zinit left in dot_zshrc or dot_config/zsh" "" "$hits"

  # Logging mocks in ~/bin, which .zshenv puts first on PATH. The first start may fill
  # caches and build the compinit dump; the second, warm one must run none of them.
  local log=$SB/fetch.log t
  mkdir -p $SB_HOME/bin
  for t in git curl wget; do ln -sf $MOCK_BIN/_mock $SB_HOME/bin/$t; done
  sb_zsh MOCK_LOG=$log -- -i -c exit >/dev/null 2>&1
  : >| $log
  trace=$(sb_zsh MOCK_LOG=$log -- -x -i -c exit 2>&1 >/dev/null)
  assert_eq "warm start runs no git, curl or wget" "" "$(<$log)"
  # zcompile is a builtin, so no mock can see it; the trace can.
  hits=$(print -r -- $trace | grep -E '> (builtin )?zcompile( |$)')
  assert_eq "warm start runs no zcompile" "" "$hits"
  rm -f $SB_HOME/bin/{git,curl,wget}
}

ZC_TMPL=.chezmoiscripts/run_onchange_after_20-zsh-zcompile.sh.tmpl

# zc_render SRC — the zcompile script as chezmoi renders it from source SRC.
zc_render() {
  chezmoi execute-template --source $1 --config $SB/chezmoi.toml --no-tty < $1/$ZC_TMPL
}
zc_hash() { zc_render $1 | sed -n 's/^# sources: //p' }

case_zcompile() {
  # AC-25: run the script as apply would, in the sandbox, after an apply (which also
  # undoes edits an earlier case made).
  sb_reapply
  assert_match "zcompile script runs" "zsh-zcompile: compiled *" "$(sb_zcompile 2>&1)"

  # Every plugin file the modules source, every module, .zshrc and .p10k.zsh.
  local plugins=$SB_HOME/.local/share/zsh/plugins f
  local -a files=(${(f)"$(sed -n 's/.*source \$zsh_plugins\/\([^ ]*\).*/\1/p' \
    $SB_HOME/.config/zsh/*.zsh)"})
  files=($plugins/$^files $SB_HOME/.config/zsh/{,guards/}*.zsh $SB_HOME/{.zshrc,.p10k.zsh})
  (( ${#files} > 12 )) && ok "found ${#files} sourced files" || fail "found sourced files" "${#files}"
  # Re-apply, as the next `chezmoi apply` does: exact externals must keep their .zwc.
  sb_reapply
  local -a missing=()
  # zsh loads FILE.zwc when FILE is not newer (whole seconds), so that is the check.
  for f in $files; do [[ -e $f.zwc && ! $f -nt $f.zwc ]] || missing+=${f#$SB_HOME/}; done
  assert_eq "each has a .zwc zsh will load, after a re-apply" "" "${missing[*]}"

  # The rendered hash follows a pin and a config source.
  local base=$(zc_hash $REPO) copy=$SB/src
  mkdir -p $copy
  git -C $REPO ls-files -coz --exclude-standard | (cd $REPO && xargs -0 tar cf -) | tar xf - -C $copy
  [[ $base == [0-9a-f](#c64) ]] && ok "rendered hash present" || fail "rendered hash present" "[$base]"
  sed -i.bak 's/9253fb1c5034410c43a0c681ff8294181c54016c/0000000000000000000000000000000000000000/' \
    $copy/.chezmoiexternal.toml
  local pinned=$(zc_hash $copy)
  [[ $pinned != $base ]] && ok "a pin change changes the hash" || fail "a pin change changes the hash"
  print -r -- '# edit' >> $copy/dot_config/zsh/keys.zsh
  [[ $(zc_hash $copy) != $pinned ]] && ok "a module change changes the hash" \
    || fail "a module change changes the hash"

  # AC-11 and AC-12 still hold with the .zwc files in place.
  case_no-fetch
  case_edit-propagation
}

# sb_reapply — chezmoi apply into the existing sandbox again, as sb_render did.
sb_reapply() {
  chezmoi apply --source $REPO --destination $SB_HOME --config $SB/chezmoi.toml \
    --persistent-state $SB/state.boltdb --exclude scripts --no-tty --force >/dev/null
}

t_run ${@:-guards}
t_done
