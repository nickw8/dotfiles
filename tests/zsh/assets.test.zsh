#!/usr/bin/env zsh
# AC-19: dotfiles-refresh-shell-assets writes to a temp file, validates it, then mv's it
# into place; a failing or invalid generator keeps the last-good file and exits non-zero.
# Usage: zsh tests/zsh/assets.test.zsh [case...]
#   atomic — mock zoxide: success replaces the file; failure and bad output keep it
#   nu     — real tools: zsh and Nushell assets for zoxide, atuin, carapace and mise
source ${0:A:h}/lib.zsh
sb_render >/dev/null

typeset -g REFRESH=$SB_HOME/.local/bin/dotfiles-refresh-shell-assets
typeset -g VENDOR=$SB_HOME/.config/zsh/vendors/zoxide.zsh

# fake_zoxide MODE — a zoxide on a mock dir: good (valid zsh), fail (exit 1 after partial
# output), bad (exit 0, invalid zsh). Sets REPLY to the dir.
fake_zoxide() {
  local d=$SB/fake-$1
  mkdir -p $d
  case $1 in
    good) print -r -- $'#!/bin/sh\necho "zz_zoxide() { :; }"' ;;
    fail) print -r -- $'#!/bin/sh\necho "zz_partial() {"\nexit 1' ;;
    bad)  print -r -- $'#!/bin/sh\necho "if then fi {"' ;;
  esac > $d/zoxide
  chmod +x $d/zoxide
  REPLY=$d
}

refresh() { sb_env PATH=$1:$SB_BASE_PATH -- sh $REFRESH $2 }

case_atomic() {
  local before mode out
  fake_zoxide good
  refresh $REPLY zoxide 2>/dev/null   # the nu half has no fake; only the zsh file matters
  assert_eq "good generator: file written" 'zz_zoxide() { :; }' "$(<$VENDOR)"

  print -r -- '# last-good' >| $VENDOR
  before=$(shasum $VENDOR)
  for mode in fail bad; do
    fake_zoxide $mode
    out=$(refresh $REPLY zoxide 2>&1)
    (( $? )) && ok "$mode generator: exits non-zero" || fail "$mode generator: exits non-zero"
    assert_eq "$mode generator: previous file byte-identical" "$before" "$(shasum $VENDOR)"
    assert_match "$mode generator: says it kept last-good" '*kept last-good*' "$out"
  done
  local -a left=($SB_HOME/.config/zsh/vendors/*.tmp.*(N))
  assert_eq "no temp files left behind" 0 ${#left}
}

case_nu() {
  # Host tools, resolved as sb_vendors does, so the real generators run.
  local t bin f
  local -a dirs
  for t in zoxide atuin carapace; do
    bin=$(mise which $t 2>/dev/null)
    [[ -x $bin ]] || { fail "$t installed (mise which $t)"; continue }
    dirs+=${bin:h}
  done
  dirs+=${$(whence -p mise):h}   # mise is not a mise-managed tool
  for t in zoxide atuin carapace mise; do
    refresh ${(j.:.)dirs} $t >/dev/null 2>&1 && ok "refresh $t exits 0" || fail "refresh $t exits 0"
    f=$SB_HOME/.config/nushell/autoload/$t.nu
    [[ -s $f ]] && ok "$t.nu produced" || fail "$t.nu produced"
  done
  for f in $SB_HOME/.config/zsh/vendors/{zoxide,atuin,carapace}.zsh $SB_HOME/.local/share/zsh/site-functions/_mise; do
    [[ -s $f ]] && zsh -n $f && ok "${f:t} produced and parses" || fail "${f:t} produced and parses"
  done
}

(( $# )) || set -- atomic nu
t_run "$@"
t_done
