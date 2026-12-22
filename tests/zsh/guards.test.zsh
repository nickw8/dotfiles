#!/usr/bin/env zsh
# AC-4..AC-10: prod guards, exercised against mocks only.
# Usage: zsh tests/zsh/guards.test.zsh [--reach|--assert-isolation|CASE...]
#   cases: reach kubectl-context kubectl-dry-run terraform liquibase unknown-target
# Every invocation first proves isolation (AC-10) and stops if it does not hold.
source ${0:A:h}/lib.zsh
sb_render >/dev/null

typeset -g LOG=$SB/mock.log ERRF=$SB/stderr OUT GPATH
typeset -ga G_ENV
typeset -g GUARD_SRC="source $SB_HOME/.config/zsh/guards/config.zsh
source $SB_HOME/.config/zsh/guards/core.zsh
source $SB_HOME/.config/zsh/guards/tools.zsh
source $SB_HOME/.config/zsh/aliases.zsh"

# g ANSWER CODE — run CODE with the deployed guards and aliases, on a PTY that types
# ANSWER, with only mocks on PATH. Sets OUT (terminal) and leaves stderr in $ERRF.
# G_ENV adds environment (MOCK_KUBE_CONTEXT=…, MOCK_TF_WORKSPACE=…, TF_WORKSPACE=…).
g() {
  : >$LOG; : >$ERRF
  OUT=$(pty_run "$1" env -i HOME=$SB_HOME TERM=dumb PATH=${GPATH:-$MOCK_BIN:/usr/bin:/bin} \
    MOCK_LOG=$LOG $G_ENV zsh -f -c "$GUARD_SRC
eval ${(q)2} 2>$ERRF")
}
val()       { g no "{ $1 } >$SB/val"; print -r -- "$(<$SB/val)"; }  # CODE's stdout only
prompted()  { [[ $OUT == *"production target detected"* ]]; }
calls()     { print -r -- ${(f)"$(<$LOG)"}; }
n_calls()   { local -a l=(${(f)"$(<$LOG)"}); print -r -- ${#${(M)l:#$1}}; }  # exact argv line

expect_prompt() {  # name answer code [text-in-prompt]
  g $2 $3
  if prompted && [[ -z ${4-} || $OUT == *$4* ]]; then ok "$1"
  else fail "$1" "no prompt${4:+ naming $4}; out=[${OUT//$'\n'/⏎}]"; fi
}
expect_run() {  # name code expected-argv-line — no prompt, real (mock) binary called once
  g no $2
  if prompted; then fail "$1" "prompted: [${OUT//$'\n'/⏎}]"
  else assert_eq "$1" 1 "$(n_calls $3)"; fi
}

case_isolation() {
  local t p
  for t in kubectl terraform liquibase aws; do
    p=$(val "whence -p $t")
    if [[ $p == $MOCK_BIN/* ]]; then ok "isolation: $t resolves to the mock"
    else fail "isolation: $t resolves to the mock" "[$p]"; print -r -- "Bail out! real binary reachable"; t_done; fi
  done
}

case_reach() {
  G_ENV=(MOCK_KUBE_CONTEXT=prod-eks)
  expect_prompt "kubectl delete on prod prompts" no 'kubectl delete pod y' prod-eks
  assert_eq "kubectl: answer other than yes cancels" 0 "$(n_calls 'kubectl delete pod y')"
  g yes 'kubectl delete pod y'
  assert_eq "kubectl: typing yes runs the command" 1 "$(n_calls 'kubectl delete pod y')"
  expect_prompt "k alias reaches the kubectl guard" no 'k delete pod y'
  G_ENV=(MOCK_KUBE_CONTEXT=prod)
  expect_prompt "ku apply on prod prompts" no 'ku apply overlays/x'
  g no 'functions[kubectl]="print -r -- VIA_FUNCTION; ${functions[kubectl]}"; ku diff overlays/x'
  if [[ $OUT != *VIA_FUNCTION* ]] && (( $(n_calls 'kubectl diff -f -') == 1 ))
  then ok "ku diff calls the real binary, not the function"
  else fail "ku diff calls the real binary, not the function" "out=[$OUT] calls=[$(calls)]"; fi
  G_ENV=(MOCK_TF_WORKSPACE=prod)
  expect_prompt "terraform apply on prod prompts" no 'terraform apply'
  G_ENV=()
  expect_prompt "liquibase update on prod prompts" no 'liquibase --url=jdbc:postgresql://prod-db/app update'
  GPATH=$MOCK_BIN/mise/shims:$MOCK_BIN:/usr/bin:/bin G_ENV=(MOCK_KUBE_CONTEXT=prod)
  assert_eq "mise shim: whence -p returns the shim" $MOCK_BIN/mise/shims/kubectl "$(val 'whence -p kubectl')"
  expect_prompt "mise shim: guard still prompts" no 'kubectl delete pod y'
  GPATH=
  print -r -- "# note: atmos is unguarded (it runs terraform itself) — follow-up"
}

case_kubectl-context() {
  G_ENV=(MOCK_KUBE_CONTEXT=dev)
  expect_prompt "--context after the subcommand decides the target" no \
    'kubectl apply -f x --context prod-eks' prod-eks
  expect_prompt "--context= after global -n decides the target" no \
    'kubectl -n a apply --context=prod-eks -f x' prod-eks
  G_ENV=(MOCK_KUBE_CONTEXT=prod)
  expect_run "explicit --context dev wins over a prod current context" \
    'kubectl apply -f x --context dev' 'kubectl apply -f x --context dev'
  g no 'kubectl --kubeconfig k.yaml delete pod y'
  assert_eq "--kubeconfig is passed to the current-context read" 1 \
    "$(n_calls 'kubectl --kubeconfig k.yaml config current-context')"
  G_ENV=(MOCK_KUBE_CONTEXT=dev)
  expect_run "--context after -- is an argument, not the target" \
    'kubectl create job j --image=x -- sh --context prod' 'kubectl create job j --image=x -- sh --context prod'
}

case_kubectl-dry-run() {
  G_ENV=(MOCK_KUBE_CONTEXT=prod)
  local v
  for v in false none; do
    expect_prompt "--dry-run=$v is a real run and prompts" no "kubectl apply -f x --dry-run=$v"
  done
  for v in --dry-run=client --dry-run=server --dry-run; do
    expect_run "$v skips the prompt" "kubectl apply -f x $v" "kubectl apply -f x $v"
  done
}

case_terraform() {
  G_ENV=(MOCK_TF_WORKSPACE=dev)
  local form
  for form in '-chdir=infra' '-chdir infra'; do
    g no "terraform $form apply"
    assert_eq "terraform $form: workspace read in the -chdir dir" 1 \
      "$(n_calls 'terraform -chdir=infra workspace show')"
  done
  G_ENV=(MOCK_TF_WORKSPACE=dev TF_WORKSPACE=prod)
  expect_prompt "TF_WORKSPACE=prod is the target" no 'terraform apply' prod
  assert_eq "TF_WORKSPACE set: workspace show not called" 0 "$(n_calls 'terraform workspace show')"
}

case_liquibase() {
  G_ENV=()
  expect_prompt "flags before the command: cmd is update, prompts" no \
    'liquibase --changelog-file x.xml --url jdbc:postgresql://prod-db/app update' 'liquibase update'
  expect_run "status on prod does not prompt" 'liquibase status --url jdbc:postgresql://prod-db/app' \
    'liquibase status --url jdbc:postgresql://prod-db/app'
  expect_prompt "--contexts names the target" no 'liquibase --contexts prod update' prod
  expect_prompt "--context-filter= names the target" no 'liquibase --context-filter=prod update' prod
}

case_unknown-target() {
  G_ENV=()
  local c
  for c in 'kubectl delete pod y' 'terraform apply' 'liquibase update'; do
    g no $c
    if [[ $(<$ERRF) == *"prod-guard: target=unknown for ${(j: :)${(z)c}[1,2]}"* ]]; then ok "$c: warns target=unknown on stderr"
    else fail "$c: warns target=unknown on stderr" "stderr=[$(<$ERRF)]"; fi
    if prompted; then fail "$c: does not prompt"; else ok "$c: does not prompt"; fi
    assert_eq "$c: mock called once with the original argv" 1 "$(n_calls $c)"
  done
}

case_isolation
typeset -a cases=(${@:#--assert-isolation})
cases=(${cases/#--reach/reach})
if (( ! $# )); then cases=(reach kubectl-context kubectl-dry-run terraform liquibase unknown-target); fi
t_run $cases
t_done
