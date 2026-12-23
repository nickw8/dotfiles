#!/usr/bin/env zsh
# Key bindings and history in the sandbox, with vendors generated.
# Usage: zsh tests/zsh/widgets.test.zsh [case...]
#   bindings — AC-15: binding ownership matrix in main and viins, all set in keys.zsh
#   history  — AC-16: native history persists; autosuggestions never ask atuin per key
#   tab      — AC-23: a Tab press reaches fzf through fzf-tab
#   picker   — fzf-tab and zoxide share one look, each with its hint header
#   autosuggest — AC-1: the suggestion is right after every bound widget, main and viins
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

# picker — AC-2, AC-3: fzf-tab (`cd <Tab>`) and zoxide (`cd x<Space><Tab>`) hand a mock fzf
# the one shared look, each its own hint header; zoxide also keeps its own defaults.
case_picker() {
  local log=$SB/fzf.log
  local -a reply look=(--layout=reverse --border=sharp --height=45% --info=inline)
  mkdir -p $SB_HOME/bin $SB_HOME/zzpick
  ln -sf $MOCK_BIN/_mock $SB_HOME/bin/fzf
  print -r -- '_zz_mock_first() { path=($HOME/bin $path) }; precmd_functions+=(_zz_mock_first)' \
    >> $SB_HOME/.config/zsh/keys.zsh
  sb_cmd MOCK_LOG=$log -- zsh -i
  PTY_DELAY=0.5 pty_run $'\x15cd \t\x15cd zzpick \t\x15exit' $reply >/dev/null 2>&1
  sed -i.bak '$d' $SB_HOME/.config/zsh/keys.zsh
  rm -f $SB_HOME/bin/fzf

  local tab=${(M)${(f)"$(<$log)"}:#fzf *--expect*} zo=${(M)${(f)"$(<$log)"}:#*--exact*}
  local -A want=(
    fzf-tab "$look --header=↑↓ move · Enter select · / select and continue · F1/F2 group"
    zoxide  "$look --exact --no-sort --cycle --keep-right --exit-0 --tabstop=1 --bind=ctrl-z:ignore,btab:up,tab:down --preview=\\command -p ls -Cp {2..} --preview-window=down,30%,sharp --header=Tab/↑↓ move · Enter cd · Esc cancel"
  )
  local name flag line
  for name in fzf-tab zoxide; do
    [[ $name == fzf-tab ]] && line=$tab || line=$zo
    if [[ -z $line ]]; then fail "$name: runs fzf" "no call in log"; continue; fi
    # fzf-tab passes argv; zoxide passes FZF_DEFAULT_OPTS, which the mock logs unparsed.
    [[ $name == zoxide ]] && line=${line//\'/}
    for flag in $look; do
      [[ $line == *[\ =]"$flag"* ]] || fail "$name: $flag" "missing from [$line]"
    done
    [[ $line == *"${want[$name]#$look }"* ]] && ok "$name: shared look, own flags and hint" \
      || fail "$name: own flags and hint" "[${want[$name]#$look }] not in [$line]"
  done

  # AC-3: the look is defined once; no other deployed file sets it for either picker.
  local f hits=()
  for flag in $look; do
    (( $(grep -cF -- $flag $SB_HOME/.config/zsh/plugins.zsh) == 1 )) || hits+="plugins.zsh:$flag"
  done
  for f in $SB_HOME/{.zshenv,.zprofile,.zshrc} $SB_HOME/.config/zsh/**/*.zsh(N); do
    [[ $f == */plugins.zsh || $f == */vendors/* ]] && continue
    grep -qE -- '--(border|height|layout)' $f && hits+=${f#$SB_HOME/}
  done
  assert_eq "picker look is defined once, in plugins.zsh" "" "${hits[*]}"
}

# autosuggest — AC-1: every bound widget leaves the suggestion right, in a PTY, in main
# and viins. Expected values follow zsh-autosuggestions' own widget lists (CLEAR,
# ACCEPT, modify for the rest) and BUFFER_MAX_SIZE=50. A probe widget on ^X^P logs
# "BUFFER|POSTDISPLAY"; it is on the IGNORE list, so autosuggestions leaves it unwrapped
# and it sees the live suggestion. preexec logs "exec|<command>" for the executing rows.
case_autosuggest() {
  local log=$SB/probe.log hist=$SB_HOME/.local/state/zsh/history
  local pad= ; local long="echo zzlong-${(l:58::a:)pad}" P=$'\x18\x10' U=$'\x15'
  local -a reply
  mkdir -p $SB_HOME/bin $SB_HOME/zzuniq-dir ${hist:h}
  ln -sf $MOCK_BIN/_mock $SB_HOME/bin/atuin
  ln -sf $MOCK_BIN/_mock $SB_HOME/bin/fzf
  # Most recent last: the history strategy suggests the newest match. Re-seeded per run,
  # since a run's own `echo zz-` would then be the newest (empty) match.
  local -a seed=(": 1700000001:0;ls -la --color" ": 1700000002:0;ls ~/zzuniq-dir/deep"
    ": 1700000003:0;sudo echo zz-again" ": 1700000004:0;$long" ": 1700000005:0;echo zz-a-b"
    ": 1700000006:0;echo zz-a-bc" ": 1700000007:0;echo zz-hello-world")
  cp $SB_HOME/.config/zsh/keys.zsh $SB/keys.zsh.orig
  print -r -- '_zz_mock_first() { path=($HOME/bin $path) }; precmd_functions+=(_zz_mock_first)
zz-probe() { print -r -- "$BUFFER|$POSTDISPLAY" >> $ZZ_LOG }
zle -N zz-probe
ZSH_AUTOSUGGEST_IGNORE_WIDGETS+=(zz-probe)
bindkey -M main "^X^P" zz-probe; bindkey -M viins "^X^P" zz-probe
_zz_exec() { print -r -- "exec|$1" >> $ZZ_LOG }; preexec_functions+=(_zz_exec)' \
    >> $SB_HOME/.config/zsh/keys.zsh

  # row: name, text typed after ^U, then one key (each written whole), expected probe line.
  # Up is pressed twice to land on the older `echo zz-a-b` (prefix search skips a line
  # equal to the prefix): a refetch would suggest "c" there, so only a clearing widget
  # leaves it empty.
  local -a rows=(
    'shows the suggestion'       'echo zz-' ''                      'echo zz-|hello-world'
    '^  accepts it'              'echo zz-' $'\x00'                 'echo zz-hello-world|'
    'Right arrow accepts it'     'echo zz-' $'\e[C'                 'echo zz-hello-world|'
    'Up clears it'               'echo zz-a' $'\e[A\e[A'           'echo zz-a-b|'
    '^R refetches for the pick'  'echo zz-' $'\x12'                 'ls -la| --color'
    'Tab refetches'              'ls ~/zzun' $'\t'                   'ls ~/zzuniq-dir/|deep'
    'Esc Esc refetches'          'echo zz-' $'\e\e'                 'sudo echo zz-|again'
    'paste refetches'            ''         $'\e[200~echo zz-\e[201~' 'echo zz-|hello-world'
    '50-char buffer suggests'    ${long[1,50]} ''                   "${long[1,50]}|${long[51,-1]}"
    '51-char buffer has none'    ${long[1,51]} ''                   "${long[1,51]}|"
  )
  local i km
  local -a names keys want
  for (( i = 1; i <= $#rows; i += 4 )); do
    names+=${rows[i]}; keys+=($U "${rows[i+1]}" "${rows[i+2]}" $P); want+=${rows[i+3]}
  done
  # Executing rows last: each one adds to history.
  keys+=($U 'echo zz-' $'\x1f' $U 'echo zz-' $'\r' $U $'exit\r')
  names+=('^_ executes it' 'Enter runs only what was typed')
  want+=('exec|echo zz-hello-world' 'exec|echo zz-')

  for km in main viins; do
    [[ $km == viins ]] && print -r -- 'bindkey -v' >> $SB_HOME/.config/zsh/keys.zsh
    : >| $log; print -rl -- $seed >| $hist
    sb_cmd MOCK_LOG=/dev/null MOCK_ATUIN_PICK='ls -la' ZZ_LOG=$log -- zsh -i
    PTY_START=3 pty_keys 0.3 "${keys[@]}" -- $reply >/dev/null 2>&1
    local -a got=(${(f)"$(<$log)"})
    for (( i = 1; i <= $#want; i++ )); do
      assert_eq "$km: ${names[i]}" "${want[i]}" "${got[i]-}"
    done
  done
  cp $SB/keys.zsh.orig $SB_HOME/.config/zsh/keys.zsh
  rm -f $SB_HOME/bin/atuin $SB_HOME/bin/fzf
}

t_run ${@:-bindings}
t_done
