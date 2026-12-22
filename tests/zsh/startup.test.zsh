#!/usr/bin/env zsh
# Interactive startup in the sandbox. Usage: zsh tests/zsh/startup.test.zsh [case...]
#   guards           — AC-3: guard functions exist on the first command
#   edit-propagation — AC-11: a config edit applies to the next shell, no cache refresh
#   no-fetch         — AC-12: pinned plugins; a warm start runs no git/curl/wget/zcompile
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

for c in ${@:-guards}; do case_$c; done
t_done
