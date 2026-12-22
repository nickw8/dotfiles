#!/usr/bin/env zsh
# AC-2: live-only environment (Ghostty terminfo, PATH, mise shims, OrbStack) survives the
# move into the chezmoi source. Usage: zsh tests/zsh/env.test.zsh [case]
source ${0:A:h}/lib.zsh
sb_render

case_env() {
  local out path_c path_l
  out=$(sb_zsh TERM_PROGRAM=ghostty -- -c 'print -r -- $TERMINFO_DIRS')
  assert_match "ghostty: TERMINFO_DIRS starts with Ghostty terminfo" \
    '/Applications/Ghostty.app/Contents/Resources/terminfo:*' "$out"

  path_c=$(sb_zsh -- -c 'print -r -- $PATH')
  path_l=$(sb_zsh -- -l -c 'print -r -- $PATH')
  local mode p
  for mode p in c "$path_c" l "$path_l"; do
    local -a parts=(${(s.:.)p})
    assert_eq "zsh -$mode: PATH has no duplicates" ${#parts} ${#${(u)parts}}
    local lb=${parts[(i)$SB_HOME/.local/bin]} hb=${parts[(i)/opt/homebrew/bin]}
    if (( lb < hb )); then ok "zsh -$mode: ~/.local/bin before Homebrew"
    else fail "zsh -$mode: ~/.local/bin before Homebrew" "$p"; fi
  done
  assert_match "zsh -c: mise shims on PATH" "*:$SB_HOME/.local/share/mise/shims:*" ":$path_c:"

  mkdir -p $SB_HOME/.orbstack/shell
  print -r -- 'export ZZ_ORBSTACK=sourced' > $SB_HOME/.orbstack/shell/init.zsh
  out=$(sb_zsh -- -l -c 'print -r -- ${ZZ_ORBSTACK-}')
  assert_eq "login shell sources OrbStack init" sourced "$out"
}

for c in ${@:-env}; do case_$c; done
t_done
