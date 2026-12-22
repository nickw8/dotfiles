#!/usr/bin/env zsh
# Completion in the sandbox, with vendors generated. Usage: zsh tests/zsh/completion.test.zsh [case...]
#   compinit  — AC-13: one compinit per start, security check kept, dump compiled and warm,
#               rebuilt when the fpath file set changes
#   ownership — AC-14: native, mise-stub and carapace owners with mise activated, no
#               bridges, fzf-tab on Tab
source ${0:A:h}/lib.zsh
sb_render >/dev/null
sb_vendors || { fail "sb_vendors"; t_done }

typeset -g DUMP=$SB_HOME/.cache/zsh/zcompdump

case_compinit() {
  local trace calls m1 m2
  sb_zsh -- -i -c exit >/dev/null 2>&1   # first start builds the dump
  m1=$(zstat +mtime $DUMP 2>/dev/null)
  sleep 1
  trace=$(sb_zsh -- -x -i -c exit 2>&1 >/dev/null)
  calls=$(print -r -- $trace | grep -cE '> compinit( |$)')
  assert_eq "compinit runs once per start" 1 "$calls"
  assert_match "compinit keeps its security check (no -C/-u)" "*> compaudit*" "$trace"
  if print -r -- $trace | grep -qE '> compinit .*-[a-zA-Z]*[Cu]'; then
    fail "compinit called without -C or -u"
  else ok "compinit called without -C or -u"; fi
  m2=$(zstat +mtime $DUMP 2>/dev/null)
  assert_eq "warm start leaves the dump mtime unchanged" "$m1" "$m2"
  if [[ -n $DUMP.zwc(#qN) && $DUMP.zwc -nt $DUMP ]]; then ok "dump is compiled (zcompdump.zwc newer)"
  else fail "dump is compiled (zcompdump.zwc newer)"; fi

  # A new completion file on fpath rebuilds the dump and its compiled form.
  print -r -- $'#compdef zz_probe\n_message probe' >| $SB_HOME/.local/share/zsh/site-functions/_zz_probe
  sleep 1
  assert_eq "new fpath file is picked up" "_zz_probe" \
    "$(sb_zsh -- -i -c 'print -r -- $_comps[zz_probe]' 2>/dev/null)"
  if (( $(zstat +mtime $DUMP) > m2 )) && [[ -e $DUMP.zwc && ! $DUMP.zwc -ot $DUMP ]]; then
    ok "fpath change rebuilds dump and zwc"
  else fail "fpath change rebuilds dump and zwc"; fi
}

case_ownership() {
  local out
  # After the first precmd, as in real use: mise registers its stubs from hook-env.
  out=$(sb_zsh -- -i -c '
    (( $+functions[_mise_hook_precmd] )) && _mise_hook_precmd
    stub() { [[ $functions[$_comps[$1]] == *"mise completion zsh --tool"* ]] && print mise || print -r -- $_comps[$1] }
    print -r -- "git=$_comps[git]"
    print -r -- "docker=$_comps[docker]"
    print -r -- "kubectl=$(stub kubectl)"
    print -r -- "helm=$(stub helm)"
    print -r -- "terraform=$_comps[terraform]"
    print -r -- "bridges=${CARAPACE_BRIDGES-unset}"
    print -r -- "tab=${$(bindkey "^I")#* }"
    print -r -- "mise=${$(whence -w _mise)#*: }"
    print -r -- "k9s=${$(whence -w _k9s)#*: }"' 2>/dev/null)
  local -A got
  local l
  for l in ${(f)out}; do got[${l%%=*}]=${l#*=}; done
  assert_match "git completion is native" "_git" "${got[git]-}"
  assert_match "docker completion is native" "_docker" "${got[docker]-}"
  assert_eq "kubectl completion is a mise stub" mise "${got[kubectl]-}"
  assert_eq "helm completion is a mise stub" mise "${got[helm]-}"
  assert_eq "terraform completion is carapace" _carapace_completer "${got[terraform]-}"
  assert_eq "CARAPACE_BRIDGES is unset" unset "${got[bridges]-}"
  assert_eq "Tab is fzf-tab-complete" fzf-tab-complete "${got[tab]-}"
  assert_eq "_mise on fpath" function "${got[mise]-}"
  assert_eq "_k9s on fpath" function "${got[k9s]-}"
  if grep -qE "compdef .*[ ']git[ ']|_carapace_completer git( |$)" \
       $SB_HOME/.config/zsh/vendors/carapace.zsh; then
    fail "vendors/carapace.zsh registers no git completer"
  else ok "vendors/carapace.zsh registers no git completer"; fi
}

zmodload -F zsh/stat b:zstat
(( $# )) || set -- compinit ownership
t_run "$@"
t_done
