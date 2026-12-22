# Powerlevel10k theme and its config (last step of dot_zshrc).

# Remaining SSO session time of the active AWS profile, for
# POWERLEVEL9K_AWS_CONTENT_EXPANSION in ~/.p10k.zsh (spec D-11). Computed in precmd and
# cached by file mtimes, so an unchanged prompt runs no external process; the segment
# expansion only reads $_aws_sso_expiry. States: Nd|Nh|Nm, expired, or empty (no SSO
# profile, no token).
zmodload zsh/datetime
zmodload -F zsh/stat b:zstat
typeset -g _aws_sso_expiry
typeset -gA _aws_sso_token    # profile -> "<config mtime> <token file>"
typeset -gA _aws_sso_expires  # profile -> "<token file> <token mtime> <expiry epoch>"

# _aws_sso_token_file PROFILE CONFIG — REPLY = the SDK token cache file for the profile's
# sso_session (or legacy sso_start_url), ~/.aws/sso/cache/<sha1(key)>.json; else empty.
_aws_sso_token_file() {
  emulate -L zsh -o extended_glob
  local want line sec key k v
  [[ $1 == default ]] && want=default || want="profile $1"
  REPLY=
  while IFS= read -r line; do
    line=${${line##[[:space:]]#}%%[[:space:]]#}
    if [[ $line == '['*']' ]]; then sec=${${line#\[}%\]}; sec=${sec##[[:space:]]#}; continue; fi
    [[ $sec == $want && $line == *=* ]] || continue
    k=${${line%%=*}%%[[:space:]]#}; v=${${line#*=}##[[:space:]]#}
    case $k in
      sso_session) key=$v; break ;;
      sso_start_url) key=$v ;;
    esac
  done < $2
  [[ -n $key ]] || return
  local -a sum=($(print -rn -- $key | ${commands[sha1sum]:-shasum}))
  REPLY=$HOME/.aws/sso/cache/$sum[1].json
}

_aws_sso_expiry_precmd() {
  emulate -L zsh -o extended_glob
  local profile=${AWS_PROFILE:-default} cfg=${AWS_CONFIG_FILE:-$HOME/.aws/config}
  local -a st
  _aws_sso_expiry=
  zstat -A st +mtime -- $cfg 2>/dev/null || return 0
  local -a tok=(${=_aws_sso_token[$profile]-})
  if [[ ${tok[1]-} != $st[1] ]]; then
    _aws_sso_token_file $profile $cfg
    _aws_sso_token[$profile]="$st[1] $REPLY"
    tok=($st[1] $REPLY)
  fi
  [[ -n ${tok[2]-} ]] && zstat -A st +mtime -- $tok[2] 2>/dev/null || return 0
  local -a exp=(${=_aws_sso_expires[$profile]-})
  if [[ ${exp[1]-} != $tok[2] || ${exp[2]-} != $st[1] ]]; then
    local json ts epoch
    IFS= read -rd '' json < $tok[2]
    [[ $json =~ '"expiresAt"[[:space:]]*:[[:space:]]*"([^"]+)"' ]] || return 0
    ts=${${match[1]%%(Z|UTC|+00:00)}%%.[0-9]#}
    TZ=UTC strftime -r -s epoch '%Y-%m-%dT%H:%M:%S' $ts 2>/dev/null || return 0
    exp=($tok[2] $st[1] $epoch)
    _aws_sso_expires[$profile]="$exp"
  fi
  local -i left=$(( exp[3] - EPOCHSECONDS ))
  if (( left < 0 )); then _aws_sso_expiry=expired; return 0; fi
  local -a parts
  (( left >= 86400 )) && parts+=$(( left / 86400 ))d
  (( left % 86400 >= 3600 )) && parts+=$(( left % 86400 / 3600 ))h
  parts+=$(( left % 3600 / 60 ))m
  _aws_sso_expiry=${(j:|:)parts}
}
autoload -Uz add-zsh-hook
add-zsh-hook precmd _aws_sso_expiry_precmd

source $zsh_plugins/powerlevel10k/powerlevel10k.zsh-theme
[[ -r ~/.p10k.zsh ]] && source ~/.p10k.zsh
