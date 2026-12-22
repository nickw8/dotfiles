#!/usr/bin/env zsh
# Key bindings and history in the sandbox, with vendors generated.
# Usage: zsh tests/zsh/widgets.test.zsh [case...]
#   bindings — AC-15: binding ownership matrix in main and viins, all set in keys.zsh
#   history  — AC-16: native history persists; autosuggestions never ask atuin per key
source ${0:A:h}/lib.zsh
sb_render >/dev/null
sb_vendors || { fail "sb_vendors"; t_done }

case_bindings() {
  local -A want=(
    '^R'   atuin-search
    '^[[A' up-line-or-beginning-search
    '^[OA' up-line-or-beginning-search
    '^[[B' down-line-or-beginning-search
    '^[OB' down-line-or-beginning-search
    '^ '   autosuggest-accept
    '^_'   autosuggest-execute
    '^I'   fzf-tab-complete
    '^[^[' sudo-command-line
  )
  local script='for km in main viins; for k in "$@"; print -r -- "$km ${$(bindkey -M $km -- $k)##* }"'
  local out km k
  out=$(sb_zsh -- -i -c $script zsh ${(k)want} 2>/dev/null)
  local -a lines=(${(f)out})
  local i=1
  for km in main viins; do
    for k in ${(k)want}; do
      assert_eq "$km ${(V)k} -> $want[$k]" "$km $want[$k]" "${lines[i++]-}"
    done
  done

  # Single owner: no other deployed config file, and no generated vendor, binds keys.
  local f hits=()
  for f in $SB_HOME/.zshrc $SB_HOME/.config/zsh/**/*.zsh(N); do
    [[ $f == */keys.zsh ]] && continue
    grep -qE '^[[:space:]]*bindkey' $f && hits+=${f#$SB_HOME/}
  done
  assert_eq "only keys.zsh binds keys" "" "${hits[*]}"
}

case_history() {
  local out
  out=$(sb_zsh -- -i -c 'print -r -- "$HISTFILE|$SAVEHIST|$HISTSIZE|${options[histignorespace]}|${(j: :)ZSH_AUTOSUGGEST_STRATEGY}"' 2>/dev/null)
  assert_eq "history parameters" \
    "$SB_HOME/.local/state/zsh/history|100000|100000|on|history completion" "$out"

  local -a reply
  sb_cmd -- zsh -i
  pty_run $'echo zz1\nexit' $reply >/dev/null 2>&1
  if grep -q 'echo zz1' $SB_HOME/.local/state/zsh/history(N) 2>/dev/null; then
    ok "PTY command persists in HISTFILE"
  else fail "PTY command persists in HISTFILE"; fi

  # Mock atuin first on PATH (~/bin) in both runs, re-prepended by a precmd hook that runs
  # after mise's, since every mise hook-env puts its tool dirs back in front. The probe run
  # forces the atuin strategy, proving the count can see per-keystroke searches; the real
  # config must log none.
  local log=$SB/atuin.log keys='git status --short .' n
  mkdir -p $SB_HOME/bin
  ln -sf $MOCK_BIN/_mock $SB_HOME/bin/atuin
  print -r -- '_zz_mock_first() { path=($HOME/bin $path) }; precmd_functions+=(_zz_mock_first)' \
    >> $SB_HOME/.config/zsh/keys.zsh
  print -r -- 'ZSH_AUTOSUGGEST_STRATEGY=(atuin)' >> $SB_HOME/.config/zsh/keys.zsh
  sb_cmd MOCK_LOG=$log -- zsh -i
  PTY_DELAY=0.05 pty_run $'\x15'$keys$'\x15exit' $reply >/dev/null 2>&1
  n=$(grep -c '^atuin search' $log 2>/dev/null)
  if (( n > 0 )); then ok "probe: atuin strategy shows up as search calls ($n)"
  else fail "probe: atuin strategy shows up as search calls" "0 calls; the check is blind"; fi

  sed -i.bak '$d' $SB_HOME/.config/zsh/keys.zsh
  : >| $log
  PTY_DELAY=0.05 pty_run $'\x15'$keys$'\x15exit' $reply >/dev/null 2>&1
  assert_eq "typing ${#keys} keys runs no atuin search" 0 "$(grep -c '^atuin search' $log)"
  rm -f $SB_HOME/bin/atuin
}

# tab — AC-23 (Tab opens fzf-tab): a real Tab press in a PTY hands the matches to fzf.
# A bound ^I is not enough: this proves the widget reaches fzf. PTY_DELAY must let ZLE start first.
case_tab() {
  local log=$SB/fzf.log
  local -a reply
  mkdir -p $SB_HOME/bin
  ln -sf $MOCK_BIN/_mock $SB_HOME/bin/fzf
  # Re-prepend ~/bin after mise's precmd, as case_history does for atuin.
  print -r -- '_zz_mock_first() { path=($HOME/bin $path) }; precmd_functions+=(_zz_mock_first)' \
    >> $SB_HOME/.config/zsh/keys.zsh
  sb_cmd MOCK_LOG=$log -- zsh -i
  PTY_DELAY=1 pty_run $'\x15ls /usr/\t\x15exit' $reply >/dev/null 2>&1
  local n=$(grep -c '^fzf .*--expect' $log 2>/dev/null)
  if (( n > 0 )); then ok "Tab on 'ls /usr/' runs fzf ($n call)"
  else fail "Tab on 'ls /usr/' runs fzf" "0 fzf calls"; fi
  sed -i.bak '$d' $SB_HOME/.config/zsh/keys.zsh
  rm -f $SB_HOME/bin/fzf
}

t_run ${@:-bindings}
t_done
