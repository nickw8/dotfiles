#!/usr/bin/env zsh
# AC-17: the AWS segment shows the SSO token expiry of the *active* profile, computed in a
# precmd hook and cached, so an unchanged prompt runs no external process.
# Usage: zsh tests/zsh/prompt.test.zsh [case]
source ${0:A:h}/lib.zsh
sb_render >/dev/null
zmodload zsh/datetime

# sso_token KEY SECONDS_FROM_NOW — writes the SDK token cache file for KEY (sso-session
# name or legacy start URL): ~/.aws/sso/cache/<sha1(KEY)>.json.
sso_token() {
  local f=$SB_HOME/.aws/sso/cache/${$(print -rn -- $1 | shasum)[1]}.json exp
  TZ=UTC strftime -s exp '%Y-%m-%dT%H:%M:%SZ' $(( EPOCHSECONDS + $2 ))
  print -r -- "{\"startUrl\":\"https://x.example/start\",\"region\":\"eu-west-2\",\"accessToken\":\"t\",\"expiresAt\":\"$exp\"}" >| $f
  REPLY=$f
}

case_aws() {
  # .zshenv sets AWS_CONFIG_FILE=$XDG_CONFIG_HOME/aws/config; the token cache is fixed.
  mkdir -p $SB_HOME/.aws/sso/cache $SB_HOME/.config/aws
  print -r -- '[profile A]
sso_session = sessA
region = eu-west-2
[sso-session sessA]
sso_start_url = https://a.example/start
sso_region = eu-west-2
[profile B]
sso_session = sessB
[sso-session sessB]
sso_start_url = https://b.example/start
[profile plain]
region = eu-west-2
[profile legacy]
sso_start_url = https://legacy.example/start
sso_region = eu-west-2' >| $SB_HOME/.config/aws/config

  local tok_a
  sso_token sessA $(( 2*3600 + 5*60 + 30 )); tok_a=$REPLY
  sleep 1
  sso_token sessB $(( 9*86400 + 3600 + 30 ))                    # newest file, unrelated profile
  sso_token https://legacy.example/start $(( 40*60 + 30 ))

  # The probe runs inside an interactive sandbox shell, in that shell itself (no subshell),
  # so the hook's cache carries from one "prompt" to the next. seg PROFILE NAME prints
  # NAME=<the p10k content expansion> after the precmd hook ran; a missing hook leaves the
  # old expansion.
  print -r -- '
seg() {
  AWS_PROFILE=$1 P9K_AWS_PROFILE=$1 P9K_AWS_REGION=
  (( $+functions[_aws_sso_expiry_precmd] )) && _aws_sso_expiry_precmd
  print -r -- "$2=${(e)POWERLEVEL9K_AWS_CONTENT_EXPANSION}"
}
print -r -- "hook=${precmd_functions[(r)_aws_sso_expiry_precmd]:-none}"
seg A A
# Unchanged second prompt: no PATH, so any external process fails loudly on stderr.
saved=($path); path=()
seg A A2 2>~/a2.err
path=($saved)
print -r -- "A2err=${(j: :)${(f)"$(<~/a2.err)"}}"
seg plain plain
seg nosuch none
seg legacy legacy
seg B B
seg A A
# Token refreshed to an already-expired one: mtime changes, so it is recomputed.
command sed -i.bak -E "s/\"expiresAt\":\"[^\"]*\"/\"expiresAt\":\"2020-01-01T00:00:00Z\"/" '$tok_a'
command touch -t 203001010000 '$tok_a'
seg A A3
' >| $SB_HOME/probe.zsh

  local out l
  out=$(sb_zsh -- -i -c 'source ~/probe.zsh' 2>/dev/null)
  local -A got
  for l in ${(f)out}; do [[ $l == [[:alnum:]]##=* ]] && got[${l%%=*}]=${l#*=}; done
  assert_eq "precmd hook registered" _aws_sso_expiry_precmd "${got[hook]-}"
  assert_eq "active profile A: 2h|5m (not newest file B)" "A 2h|5m" "${got[A]-}"
  assert_eq "unchanged second prompt: same, no external process" "A 2h|5m" "${got[A2]-}"
  assert_eq "unchanged second prompt: nothing on stderr" "" "${got[A2err]-missing}"
  assert_eq "profile without SSO: empty" "plain" "${got[plain]-}"
  assert_eq "unknown profile: empty" "nosuch" "${got[none]-}"
  assert_eq "legacy sso_start_url profile" "legacy 40m" "${got[legacy]-}"
  assert_eq "profile B: its own token" "B 9d|1h|0m" "${got[B]-}"
  assert_eq "token file touched: recomputed as expired" "A expired" "${got[A3]-}"
}

t_run ${@:-aws}
t_done
