#!/usr/bin/env zsh
# Usage: zsh tests/zsh/env.test.zsh [case...]
#   env  — AC-2: live-only environment (Ghostty terminfo, PATH, mise shims, OrbStack)
#          survives the move into the chezmoi source
#   mise — AC-18: mise is activated at runtime and keeps the inherited environment
#   fresh-assets — AC-26: run_once_02 calls the deployed dotfiles-refresh-shell-assets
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

case_mise() {
  # The product path: the refresh the mise install hooks run, from the host mise.
  local mise_bin=$(whence -p mise) out
  sb_env PATH=${mise_bin:h}:$SB_BASE_PATH -- \
    sh $SB_HOME/.local/bin/dotfiles-refresh-shell-assets mise >/dev/null 2>&1
  if [[ -e $SB_HOME/.config/zsh/vendors/mise.zsh ]]; then fail "vendors/mise.zsh does not exist"
  else ok "vendors/mise.zsh does not exist"; fi
  [[ -s $SB_HOME/.local/share/zsh/site-functions/_mise ]] && ok "_mise generated" || fail "_mise generated"
  [[ -s $SB_HOME/.config/nushell/autoload/mise.nu ]] && ok "mise.nu generated" || fail "mise.nu generated"

  local fx=$SB/fx
  mkdir -p $fx
  print -r -- $'[env]\nZZ = "1"' > $fx/mise.toml
  out=$(sb_zsh AWS_REGION=eu-west-2 MISE_TRUSTED_CONFIG_PATHS=$fx -- -i -c "
    print -r -- region=\${AWS_REGION-unset}
    cd $fx; print -r -- in=\${ZZ-unset}
    cd /;   print -r -- out=\${ZZ-unset}" 2>/dev/null)
  local -A got
  local l
  for l in ${(f)out}; do [[ $l == [[:alnum:]]##=* ]] && got[${l%%=*}]=${l#*=}; done
  assert_eq "inherited AWS_REGION kept" eu-west-2 "${got[region]-}"
  assert_eq "mise.toml [env] applied on cd" 1 "${got[in]-}"
  assert_eq "mise.toml [env] removed on leaving" unset "${got[out]-}"
  assert_match "zsh -c: jq resolves to a mise shim" "*/mise/shims/jq" \
    "$(sb_zsh -- -c 'whence -p jq')"
}

case_fresh-assets() {
  # AC-26: a fresh machine's mise install step must reach the asset refresh.
  local f=$SB/run_once_02.sh
  chezmoi execute-template --source $REPO --config $SB/chezmoi.toml --no-tty \
    < $REPO/run_once_02_install_mise.sh.tmpl >| $f
  sh -n $f && ok "rendered run_once_02 passes sh -n" || fail "rendered run_once_02 passes sh -n"
  assert_eq "run_once_02 has no zsh/user/ path" "" "$(grep -n 'zsh/user/' $f)"
  assert_eq "run_once_02 invokes dotfiles-refresh-shell-assets mise" 1 \
    "$(grep -c '^ *"$HOME/.local/bin/dotfiles-refresh-shell-assets" mise$' $f)"
}

t_run ${@:-env}
t_done
