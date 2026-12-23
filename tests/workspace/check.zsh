#!/usr/bin/env zsh
# Workspace checks: Rex config, Sesh config and discovery, the Neovim autocmd, the
# Rex preferences, rollback (spec workspace-management-architecture).
# Usage: zsh tests/workspace/check.zsh CASE...
# Offline cases render the source into a sandbox HOME. rex, resume and security also
# need the rex CLI and fail without it; scripts/verify.d/30-workspace.sh skips them then.
# Live cases (live-*) run against the user's Rex server and app. They create and kill
# only their own sessions, and give the app back the session it was showing.
source ${0:A:h:h}/zsh/lib.zsh

# --- sandbox ------------------------------------------------------------------------

# ws_sandbox — SB and SB_HOME as sb_render sets them, but resolved: macOS /tmp and /var
# are symlinks, and Sesh's name rules match the resolved, home-collapsed path.
ws_sandbox() {
  SB=${$(mktemp -d "${TMPDIR:-/tmp}/ws-sb.XXXXXX"):A}
  SB_HOME=$SB/home
  mkdir -p $SB_HOME
  sb_config $SB/chezmoi.toml
  WS_DIRS+=$SB
}
# Every sandbox of the run, removed at exit (sb_cleanup knows only the last SB).
# The only zshexit hook: when exit runs inside a function (t_done), zsh runs just the
# first one. Other cleanups go in WS_EXIT.
typeset -ga WS_DIRS WS_EXIT
ws_cleanup() {
  local f
  for f in $WS_EXIT; do $f; done
  (( ! $#WS_DIRS )) || rm -rf -- $WS_DIRS
}
zshexit_functions+=(ws_cleanup)

# ws_render [SRC [DEST]] — render SRC's ~/.config into DEST (default SB_HOME). HOME is
# DEST, so templates that read ~ (the registry, D-21) see the sandbox, not the user.
ws_render() {
  local src=${1:-$REPO} dest=${2:-$SB_HOME}
  mkdir -p $dest
  env HOME=$dest chezmoi apply --source $src --destination $dest --config $SB/chezmoi.toml \
    --persistent-state $dest.boltdb --exclude scripts,externals --no-tty --force $dest/.config
}

# ws_registry — a registry index in the sandbox: infrastructure (aliases atmos, infra) and
# beta, whose folder is b-old. Same table `workspace.sh refresh` writes.
WS_INDEX_HEAD='| Name | Aliases | Purpose | Path | URL |'
ws_registry() {
  local f=$SB_HOME/.claude/workspace/index.md
  mkdir -p ${f:h}
  print -r -- "# Workspace index

$WS_INDEX_HEAD
|------|---------|---------|------|-----|
| infrastructure | atmos, infra | IaC | ~/projects/g/infrastructure | https://example.invalid/i |
| beta |  | renamed folder | ~/projects/b-old | https://example.invalid/b |" >| $f
}

# ws_fixture — repos and worktrees under the sandbox ~/projects (AC-4), plus zoxide
# history holding repo a and a worktree that is then deleted.
ws_fixture() {
  local p=$SB_HOME/projects d
  for d in a/.git g/infrastructure/.git b-old/.git \
    a/.claude/worktrees/{eq-1-fix-x,eq-1-fix-x-sp86,t1,gone} \
    g/infrastructure/.claude/worktrees/feature+EQ-2_y; do
    mkdir -p $p/$d
  done
  ws_env -- zoxide add $p/a $p/a/.claude/worktrees/gone
  rm -r $p/a/.claude/worktrees/gone
}

# ws_env [VAR=v]... -- CMD — sb_env with the host sesh and zoxide on PATH, and zoxide's
# and Sesh's data in the sandbox.
ws_env() {
  local -a extra
  while (( $# )) && [[ $1 != -- ]]; do extra+=$1; shift; done
  shift
  sb_env PATH=${$(mise which sesh):h}:${$(mise which zoxide):h}:$SB_BASE_PATH \
    _ZO_DATA_DIR=$SB/zoxide XDG_DATA_HOME=$SB_HOME/.local/share $extra -- "$@"
}

# ws_names — `sesh list` names in the sandbox, one per line.
ws_names() { ws_env -- sesh list }

# count_lines TEXT LINE — how many lines of TEXT equal LINE.
count_lines() { print -r -- ${#${(M)${(f)1}:#$2}} }

# rex_check FILE — `rex config check --json` of a rendered init.lua; fails without rex.
rex_check() {
  (( $+commands[rex] )) || { fail "rex CLI not on PATH"; return 1 }
  rex config check $1 --json
}

# --- offline cases ------------------------------------------------------------------

# AC-2. The rendered config loads; the server's keymap (the live config, asserted equal
# to the render) has every D-7 sequence; no macOS-reserved Cmd key is bound.
case_rex() {
  ws_sandbox; ws_render >/dev/null || { fail "rex: render"; return }
  local j
  j=$(rex_check $SB_HOME/.config/rex/init.lua) || { fail "rex: config check exits 0"; return }
  ok "rex: config check exits 0"
  assert_eq "rex: no diagnostics" 0 "$(jq '.diagnostics | length' <<<$j)"
  diff -r $SB_HOME/.config/rex ~/.config/rex >/dev/null &&
    ok "rex: live config is the render" || fail "rex: live ~/.config/rex differs from the render (chezmoi apply)"
  local km=$(rex keymap --json) k
  for k in o b a x p e g r h j k l v s shift+h shift+j shift+k shift+l z c n shift+n \
    '[' y shift+/ t ctrl+a; do
    [[ -n $(jq -r --arg k $k '.bindings[] | select(.keys == ["ctrl+a", $k]) | .action' <<<$km) ]] &&
      ok "rex: ctrl+a>$k bound" || fail "rex: ctrl+a>$k bound"
  done
  assert_eq "rex: no reserved Cmd key bound" "" \
    "$(jq -r '.bindings[] | .keys[0] | select(test("^cmd\\+(h|m|q|tab|space|grave)$"))' <<<$km)"
}

# AC-3. Claude resumes only under ~/projects; every other built-in agent rule is off.
case_resume() {
  ws_sandbox; ws_render >/dev/null || { fail "resume: render"; return }
  local j
  j=$(rex_check $SB_HOME/.config/rex/init.lua) || { fail "resume: config check"; return }
  assert_eq "resume: claude dir" "~/projects" \
    "$(jq -r '.resume_rules[] | select(.name == "claude") | .rule.dir' <<<$j)"
  assert_eq "resume: only claude in force" claude "$(jq -r '[.resume_rules[].name] | join(",")' <<<$j)"
  assert_eq "resume: the rest are off by init.lua" "codex,copilot,crush,gemini,opencode,pi,vibe" \
    "$(jq -r '[.resume_rules_omitted[] | select(.source | startswith("init.lua")) | .name] | sort | join(",")' <<<$j)"
}

# AC-4. One frecency list: globbed repos and worktrees at both depths, zoxide rows, each
# once as a ~/ path, nothing for a deleted dir; Sesh keeps no store of its own. The picker
# lists paths; names apply on connect only (R-2), so live-names asserts them.
case_discovery() {
  ws_sandbox; ws_registry; ws_render >/dev/null || { fail "discovery: render"; return }
  ws_fixture
  local rows=$(ws_names) p
  for p in a g/infrastructure a/.claude/worktrees/{eq-1-fix-x,eq-1-fix-x-sp86,t1} \
    g/infrastructure/.claude/worktrees/feature+EQ-2_y; do
    assert_eq "discovery: ~/projects/$p listed once" 1 "$(count_lines $rows "~/projects/$p")"
  done
  assert_eq "discovery: deleted worktree not listed" "" "$(print -r -- $rows | grep gone)"
  assert_eq "discovery: list_command set" "list_command = \"$SB_HOME/.config/sesh/dirs\"" \
    "$(grep '^list_command' $SB_HOME/.config/sesh/sesh.toml)"
  ws_env -- sesh connect $SB_HOME/projects/a >/dev/null 2>&1
  [[ ! -e $SB_HOME/.local/share/sesh/frecency.txt ]] &&
    ok "discovery: no Sesh frecency store" || fail "discovery: sesh connect wrote frecency.txt"
}

# AC-25. Short-name rules come from the registry index by path; without it, none, and the
# picker still lists the repo. A table the template cannot read fails the render, and
# rendering never writes the index.
case_registry() {
  ws_sandbox; ws_registry; ws_render >/dev/null || { fail "registry: render"; return }
  ws_fixture
  local toml=$SB_HOME/.config/sesh/sesh.toml p
  for p in g/infrastructure:infra b-old:beta; do
    assert_eq "registry: one rule for ${p%:*}" 1 "$(grep -c "^find = '\^~/projects/${p%:*}(" $toml)"
    assert_eq "registry: it replaces with ${p#*:}" "replace = '${p#*:}\${1}'" \
      "$(grep -A1 "^find = '\^~/projects/${p%:*}(" $toml | tail -1)"
  done
  local index=$SB_HOME/.claude/workspace/index.md
  local sum=$(shasum $index)
  assert_eq "registry: render leaves the index alone" $sum "$(ws_render >/dev/null; shasum $index)"
  sed -i '' 's/| Aliases |/| Alias |/' $index
  ws_render >/dev/null 2>&1 && fail "registry: a renamed column fails the render" ||
    ok "registry: a renamed column fails the render"
  ws_registry; sed -i '' 's/| IaC |/|/' $index
  ws_render >/dev/null 2>&1 && fail "registry: a short row fails the render" ||
    ok "registry: a short row fails the render"
  rm -r $SB_HOME/.claude
  ws_render >/dev/null || { fail "registry: render without the index"; return }
  assert_eq "registry: no alias rules without the index" 0 "$(grep -c "^find = '\^~/projects/[^(]\+(" $toml)"
  assert_eq "registry: repo still listed without the index" 1 \
    "$(count_lines "$(ws_names)" "~/projects/g/infrastructure")"
}

# AC-5. `sesh list` median over 10 runs on this machine's real data. A timing budget, so
# run by hand, never in verify: load on the machine makes it flaky.
case_bench() {
  zmodload zsh/datetime
  local -a ms
  local i t
  for i in {1..10}; do
    t=$EPOCHREALTIME; sesh list >/dev/null; ms+=$(( (EPOCHREALTIME - t) * 1000 ))
  done
  local med=${${(n)ms}[6]}
  (( med <= 100 )) && ok "bench: sesh list median ${med%.*} ms <= 100" ||
    fail "bench: sesh list median ${med%.*} ms > 100"
}

# nv DIR OUT [ARGS...] — headless nvim in DIR on the rendered config, with plugins from
# the host and state in the sandbox. A Lua chunk can write its answer to $OUT.
nv() {
  local dir=$1 out=$2; shift 2
  ( cd $dir && OUT=$out XDG_CONFIG_HOME=$SB_HOME/.config XDG_STATE_HOME=$SB/state \
    XDG_CACHE_HOME=$SB/cache nvim --headless "$@" )
}

# AC-10. persistence.nvim keeps one session per worktree, and plain nvim loads only its own.
# Headless nvim never fires UIEnter, so LazyVim's VeryLazy (which loads autocmds.lua)
# needs `doautocmd UIEnter`; without it no session loads and the test could not tell.
case_nvim() {
  ws_sandbox; ws_render >/dev/null || { fail "nvim: render"; return }
  local r=$SB/r w
  git init -q $r && git -C $r commit -q --allow-empty -m init
  for w in t1 t2; do git -C $r worktree add -q $r/.claude/worktrees/$w 2>/dev/null; done
  local t1=$r/.claude/worktrees/t1 t2=$r/.claude/worktrees/t2
  print x >| $t1/f1
  local cur='lua vim.fn.writefile({require("persistence").current()}, vim.env.OUT)'
  nv $t1 $SB/c1 -c $cur -c 'qa!'; nv $t2 $SB/c2 -c $cur -c 'qa!'
  local c1=$(<$SB/c1) c2=$(<$SB/c2)
  [[ $c1 != $c2 ]] && ok "nvim: session files differ" || fail "nvim: one session file for both worktrees"
  [[ $c1 == *${t1//\//%}* && $c2 == *${t2//\//%}* ]] &&
    ok "nvim: each file encodes its worktree" || fail "nvim: session paths" "$c1 | $c2"
  nv $t1 $SB/x f1 -c 'lua require("persistence").save()' -c 'qa!'
  local bufs='lua vim.defer_fn(function()
    local t = {}
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
      if vim.bo[b].buflisted and vim.api.nvim_buf_get_name(b) ~= "" then
        t[#t + 1] = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(b), ":t")
      end
    end
    vim.fn.writefile(t, vim.env.OUT); vim.cmd("qa!")
  end, 1000)'
  nv $t1 $SB/b1 -c 'doautocmd UIEnter' -c $bufs
  nv $t2 $SB/b2 -c 'doautocmd UIEnter' -c $bufs
  assert_eq "nvim: plain nvim in t1 restores f1" f1 "$(<$SB/b1)"
  assert_eq "nvim: plain nvim in t2 loads nothing from t1" "" "$(<$SB/b2)"
  # The guards: a file argument, or a cwd that is not a git root, restores nothing.
  print y >| $t1/f2
  nv $t1 $SB/b3 f2 -c 'doautocmd UIEnter' -c $bufs
  assert_eq "nvim: nvim FILE in t1 opens only FILE" f2 "$(<$SB/b3)"
  local plain=$SB/plain
  mkdir -p $plain && print z >| $plain/p1
  nv $plain $SB/x p1 -c 'lua require("persistence").save()' -c 'qa!'
  nv $plain $SB/b4 -c 'doautocmd UIEnter' -c $bufs
  assert_eq "nvim: plain nvim outside git restores nothing" "" "$(<$SB/b4)"
}

# AC-11. Startup budget (median of 10). A timing budget like bench: by hand, not verify.
case_nvim-startup() {
  ws_sandbox; ws_render >/dev/null || { fail "nvim-startup: render"; return }
  local -a ms
  local i
  nv $SB $SB/warm +'qa!'
  for i in {1..10}; do
    nv $SB $SB/x --startuptime $SB/st$i +'qa!'
    ms+=$(awk '/NVIM STARTED/ { t = $1 } END { print t + 0 }' $SB/st$i)
  done
  local med=${${(n)ms}[6]}
  (( med <= 22 )) && ok "nvim-startup: median $med ms <= 22" ||
    fail "nvim-startup: median $med ms > 22"
}

# AC-11. Theme and extras unchanged.
case_nvim-preserve() {
  ws_sandbox; ws_render >/dev/null || { fail "nvim-preserve: render"; return }
  nv $SB $SB/cn -c 'lua vim.fn.writefile({vim.g.colors_name or ""}, vim.env.OUT)' -c 'qa!'
  assert_eq "nvim-preserve: theme" github_dark_high_contrast "$(<$SB/cn)"
  git -C $REPO diff --quiet main -- dot_config/nvim/lazyvim.json &&
    ok "nvim-preserve: lazyvim.json unchanged" || fail "nvim-preserve: lazyvim.json changed"
}

# AC-13. Unix-socket listener only, no tailnet or pairing; no secrets in the config.
case_security() {
  (( $+commands[rex] )) || { fail "security: rex CLI not on PATH"; return }
  local s=$(rex api call server.status)
  assert_eq "security: one unix listener" unix "$(jq -r '[.listeners[].transport] | join(",")' <<<$s)"
  assert_eq "security: tailscale disabled" disabled "$(jq -r .tailscale.state <<<$s)"
  assert_eq "security: pairing off" off "$(jq -r .pairing.state <<<$s)"
  assert_eq "security: no secret-like strings" "" "$(cd $REPO && grep -rlE 'AWS_|TOKEN|SECRET|PASSWORD|--env' \
    dot_config/rex dot_config/sesh .chezmoitemplates/rex-defaults.plist)"
}

# AC-18. No multiplexer: interactive zsh starts silently with rex and sesh gone, and
# nothing writes ~/.claude.
case_portability() {
  sb_render >/dev/null || { fail "portability: render"; return }
  WS_DIRS+=$SB
  # A machine without sesh: its pin, install and shim gone. rex is never on the sandbox
  # PATH. The mise data dir is the host's, linked entry by entry, minus sesh.
  sed -i "" "/joshmedeski\/sesh/d" $SB_HOME/.config/mise/config.toml
  local md=$SB/mise f
  mkdir -p $md/installs $md/shims
  for f in $HOST_MISE_DATA/*(N); do
    [[ ${f:t} == (installs|shims) ]] || ln -s $f $md/
  done
  for f in $HOST_MISE_DATA/installs/*(N); do
    [[ ${f:t} == *sesh* ]] || ln -s $f $md/installs/
  done
  for f in $HOST_MISE_DATA/shims/*(N); do
    [[ ${f:t} == (sesh|rex) ]] || ln -s $f $md/shims/
  done
  rm $SB_HOME/.local/share/mise/shims && ln -s $md/shims $SB_HOME/.local/share/mise/shims
  local HOST_MISE_DATA=$md
  assert_eq "portability: no sesh or rex in the sandbox" "" \
    "$(sb_zsh -- -i -c 'whence -p sesh rex' 2>/dev/null)"
  assert_eq "portability: interactive startup prints no stderr" "" \
    "$(sb_zsh -- -i -c exit 2>&1 >/dev/null)"
  [[ ! -e $SB_HOME/.claude ]] && ok "portability: nothing wrote ~/.claude" ||
    fail "portability: ~/.claude created" "$(ls -A $SB_HOME/.claude)"
}

# AC-19. The rendered apply script writes every allowlisted key into a scratch domain and
# leaves volatile keys alone; the plist holds no never-synced key; capture is a no-op.
case_defaults() {
  [[ $OSTYPE == darwin* ]] || { ok "defaults: not macOS, nothing to sync"; return }
  ws_sandbox
  local plist=$REPO/.chezmoitemplates/rex-defaults.plist d=com.superlogical.rex.wsmtest k e
  local -a keys=(${(f)"$(sed -n 's/^\t<key>\(.*\)<\/key>$/\1/p' $plist)"})
  assert_eq "defaults: never-synced keys absent" "" "$(print -rl -- $keys | grep -E \
    '^NSWindow Frame|lastFocusedSession|programActivitySeen|^RexSync\.servers$|^rex\.local-server\.|^SULastCheckTime$|^NSOSPLastRootDirectory$|^Onboarding\.|^Shortcuts\..*Prompt$')"
  chezmoi execute-template --source $REPO --config $SB/chezmoi.toml --no-tty \
    < $REPO/.chezmoiscripts/run_onchange_after_30-rex-defaults.sh.tmpl >| $SB/apply.zsh
  defaults delete $d 2>/dev/null
  defaults write $d RexSync.servers -data 0a0b0c
  defaults write $d Workspace.lastFocusedSession -data 0d0e
  defaults export $d $SB/before.plist
  zsh $SB/apply.zsh $d >/dev/null || fail "defaults: apply script exits 0"
  defaults export $d $SB/after.plist
  defaults delete $d
  for k in RexSync.servers Workspace.lastFocusedSession; do
    e=${k//./\\.}
    cmp -s <(plutil -extract $e xml1 -o - $SB/before.plist) <(plutil -extract $e xml1 -o - $SB/after.plist) &&
      ok "defaults: $k untouched" || fail "defaults: $k changed"
  done
  local -a bad
  for k in $keys; do
    e=${k//./\\.}
    cmp -s <(plutil -extract $e xml1 -o - $plist) <(plutil -extract $e xml1 -o - $SB/after.plist) || bad+=$k
  done
  assert_eq "defaults: all ${#keys} keys written with the source value" "" "$bad"
  # Capture into the sandbox, never over the tracked plist. A Rex that never ran has no
  # domain: capture fails, or writes no keys, and the cmp fails.
  if REX_DEFAULTS_OUT=$SB/captured.plist $REPO/scripts/rex-defaults-capture >/dev/null 2>&1; then
    cmp -s $plist $SB/captured.plist && ok "defaults: live Rex preferences match the source" ||
      fail "defaults: live Rex preferences differ from the source" \
        "diff $plist $SB/captured.plist; run scripts/rex-defaults-capture to take them"
  else
    fail "defaults: capture failed (has Rex run on this machine?)"
  fi
}

# AC-21. The docs carry the sections and rows the spec names.
case_docs() {
  local f s
  local -A want=(
    docs/usage/rex.md "Keybindings|Tips|App settings|Docs"
    docs/usage/workspace.md "Workspaces|Floats|Agents|Restore|Security|Upgrade and rollback"
  )
  for f in ${(k)want}; do
    for s in ${(s:|:)want[$f]}; do
      grep -qE "^##+ $s\$" $REPO/$f 2>/dev/null && ok "docs: $f has $s" || fail "docs: $f has $s"
    done
  done
  grep -q 'https://' $REPO/docs/usage/rex.md 2>/dev/null && ok "docs: rex.md links Rex docs" ||
    fail "docs: rex.md links Rex docs"
  [[ -f $REPO/docs/adr/0001-workspace-keymap.md ]] && ok "docs: ADR 0001" || fail "docs: ADR 0001"
  local -a rows=(
    "docs/patterns/index.yml|rex module"
    "docs/patterns/index.yml|sesh source"
    "docs/architecture/change-impact.md|\.claude/worktrees"
    "docs/architecture/debt.md|Rex auto-update"
    "docs/architecture/debt.md|[Cc]lipboard read"
    "AGENTS.md|tmux"
  )
  local r
  for r in $rows; do
    grep -qE -- ${r#*|} $REPO/${r%%|*} 2>/dev/null && ok "docs: ${r%%|*} has ${r#*|}" ||
      fail "docs: ${r%%|*} has ${r#*|}"
  done
}

# AC-22. Reverting the branch drops ~/.config/{rex,sesh} from the render and leaves nvim
# as main renders it; the doc's removal step cleans a machine that had them.
case_rollback() {
  ws_sandbox
  local base=$(git -C $REPO merge-base HEAD main) doc=$REPO/docs/usage/workspace.md
  mkdir -p $SB/main $SB/rev
  git -C $REPO archive $base | tar xf - -C $SB/main
  sb_copy_source $SB/rev
  git -C $REPO diff --binary $base HEAD | git -C $SB/rev apply -R ||
    { fail "rollback: revert applies"; return }
  ws_render $SB/main $SB/out-main >/dev/null && ws_render $SB/rev $SB/out-rev >/dev/null ||
    { fail "rollback: render"; return }
  [[ ! -e $SB/out-rev/.config/rex && ! -e $SB/out-rev/.config/sesh ]] &&
    ok "rollback: no rex or sesh config" || fail "rollback: rex or sesh config rendered"
  diff -r $SB/out-main/.config/nvim $SB/out-rev/.config/nvim >/dev/null &&
    ok "rollback: nvim config as on main" || fail "rollback: nvim config differs from main"
  # A machine that applied the branch, then the revert: chezmoi leaves the old targets.
  ws_render $REPO $SB/out-cur >/dev/null && ws_render $SB/rev $SB/out-cur >/dev/null
  local step=$(grep -m1 -E '^rm -r ~/\.config/rex ~/\.config/sesh$' $doc 2>/dev/null)
  [[ -n $step ]] || { fail "rollback: doc has the removal step"; return }
  env HOME=$SB/out-cur sh -c $step
  [[ ! -e $SB/out-cur/.config/rex && ! -e $SB/out-cur/.config/sesh ]] &&
    ok "rollback: removal step leaves no rex or sesh config" || fail "rollback: removal step"
  local w
  for w in "Integrate with available agents" "Remote Control" "otification" "defaults delete"; do
    grep -q $w $doc && ok "rollback: doc reverts $w" || fail "rollback: doc reverts $w"
  done
}

# --- live harness -------------------------------------------------------------------

typeset -g LIVE_APP LIVE_SHOWN
typeset -ga LIVE_SESSIONS
# Every session that existed before the run: live_kill refuses all of them.
typeset -gA LIVE_PRE

# live_init — the Rex.app client and the session it shows. Fails the run without them.
live_init() {
  [[ -n $LIVE_APP ]] && return
  local row
  row=$(rex client ls --json 2>/dev/null | jq -c '[.clients[] | select(.info.kind=="app")][0] // empty')
  [[ -n $row ]] || { fail "live: no Rex.app client connected"; t_done }
  LIVE_APP=$(jq -r .client_id <<<$row)
  LIVE_SHOWN=$(jq -r '.session_ids[0] // empty' <<<$row)
  local s
  for s in ${(f)"$(live_ids)"}; do LIVE_PRE[$s]=1; done
  (( $#LIVE_PRE )) || { fail "live: cannot list sessions"; t_done }
  WS_EXIT+=(live_cleanup)
}

# live_new LABEL [-c DIR] [-- CMD...] — a test session; sets reply=(session block).
live_new() {
  local j
  j=$(rex new --json "$@") || return 1
  reply=($(jq -r '.session_id, .initial_windows[0].block_ids[0]' <<<$j))
  LIVE_SESSIONS+=$reply[1]
  sleep 1
}

# live_show SESSION — the app's client actions act on its focused block, whatever
# block_id says, so a test session must be on screen before one runs.
live_show() { rex -C $LIVE_APP do session.select session_id=$1 >/dev/null && sleep 0.5 }

# live_perform SESSION ACTION ARGS_JSON — ask the app to perform one of its actions.
live_perform() {
  rex api call client.perform \
    "{\"client_id\":\"$LIVE_APP\",\"session_id\":\"$1\",\"action\":\"$2\",\"args\":$3}" >/dev/null
}

live_cleanup() {
  [[ -z $LIVE_SHOWN ]] || rex -C $LIVE_APP do session.select session_id=$LIVE_SHOWN >/dev/null 2>&1
  live_end
}

# live_kill SESSION — kill a session this run created; never one from before the run.
live_kill() {
  [[ -n $1 && -z ${LIVE_PRE[$1]-} ]] || { fail "live: refused to kill pre-existing session [$1]"; return 1 }
  rex kill $1 >/dev/null 2>&1
}

# keymap_action KEY... — the action bound to that key sequence, or nothing.
keymap_action() {
  rex keymap --json | jq -r --argjson k "$(jq -nc '$ARGS.positional' --args "$@")" \
    '.bindings[] | select(.keys == $k and (.mode // "") == "") | "\(.action) \(.args // {} | tojson)"'
}

typeset -g LIVE_FIX

# live_fixture — repo a with worktrees t1, t2 and eq-1-fix-x (each with sub/), under the
# real ~/projects: actions run in the server with the user's sesh.toml, whose D-4 rules
# anchor there. Hidden, so the picker's globs skip it; removed with its zoxide rows at exit.
live_fixture() {
  [[ -n $LIVE_FIX ]] && return
  LIVE_FIX=${$(mktemp -d ~/projects/.wsmtest-XXXXXX):A}
  WS_EXIT+=(live_fixture_cleanup)
  local a=$LIVE_FIX/a w
  git init -q $a && git -C $a commit -q --allow-empty -m init
  for w in t1 t2 eq-1-fix-x; do
    git -C $a worktree add -q $a/.claude/worktrees/$w 2>/dev/null && mkdir $a/.claude/worktrees/$w/sub
  done
}
live_fixture_cleanup() {
  [[ -n $LIVE_FIX ]] || return 0
  zoxide query --list 2>/dev/null | grep -F $LIVE_FIX | while read -r d; do zoxide remove $d; done
  rm -rf -- $LIVE_FIX
}

# live_ids — every session id on the server, one per line.
live_ids() { rex api call session.list | jq -r '.sessions[].session_id' }
live_n() { rex api call session.list | jq ".sessions | length" }

# live_since BEFORE — reply=(sessions not in BEFORE, a live_ids output), tracked for
# live_end. Sets reply, never prints: tracking inside $(...) would be lost with the subshell.
live_since() {
  local -A old
  local s
  for s in ${(f)1}; do old[$s]=1; done
  reply=()
  for s in ${(f)"$(live_ids)"}; do
    [[ -n ${old[$s]-} ]] || reply+=$s
  done
  LIVE_SESSIONS+=($reply)
}

# live_count LABEL — sessions with that label.
live_count() { rex api call session.list | jq --arg l $1 '[.sessions[] | select(.label == $l)] | length' }

live_label() { rex api call session.list | jq -r --arg s $1 '.sessions[] | select(.session_id == $s) | .label' }
live_view() { rex api call session.view "{\"session_id\":\"$1\"}" }

# live_blocks SESSION — every block id in the session, one per line.
live_blocks() { live_view $1 | jq -r '.windows[].layers[].blocks[].block_id' }

# live_proc SESSION BLOCK FIELD — a field of the block's foreground process (cwd, pid, name).
live_proc() {
  rex api call block.method "{\"session_id\":\"$1\",\"block_id\":\"$2\",\"method\":\"process\"}" |
    jq -r ".foreground.$3 // empty"
}

# live_wait SESSION BLOCK FIELD VALUE — poll up to 5 s for the field; prints its last value.
live_wait() {
  local v i
  for i in {1..25}; do
    v=$(live_proc $1 $2 $3)
    [[ $v == $4 ]] && break
    sleep 0.2
  done
  print -r -- $v
}

# live_sh SESSION BLOCK CMD — type CMD and Enter into a shell block.
live_sh() { rex send -s $1 -b $2 $3 >/dev/null && rex send-key -s $1 -b $2 enter >/dev/null }

# live_do ACTION SESSION BLOCK — run an init.lua action as a key press on BLOCK. An action
# may refuse with a notice (nonzero exit); callers assert the state, not the exit.
live_do() { rex do $1 -s $2 -b $3 --origin key >/dev/null 2>&1 }

# live_new_block SESSION BEFORE — the first block id not in BEFORE (live_blocks output).
live_new_block() {
  local -A old
  local b
  for b in ${(f)2}; do old[$b]=1; done
  for b in ${(f)"$(live_blocks $1)"}; do [[ -n ${old[$b]-} ]] || { print -r -- $b; return }; done
}

# live_first SESSION — the session's first block.
live_first() { live_blocks $1 | head -1 }

# live_end — kill this case's sessions now, so the next case starts clean.
live_end() {
  local s
  for s in $LIVE_SESSIONS; do live_kill $s; done
  LIVE_SESSIONS=()
}

# --- cases --------------------------------------------------------------------------

# AC-2b. client.key from the CLI never reaches init.lua bindings (it reports
# handled:false for every key), so the key routing itself was confirmed by hand. This
# checks the rest: what the two sequences are bound to, and that the passthrough prints
# exactly one ^A in a program.
case_live-prefix() {
  live_init
  assert_eq "ctrl+a ctrl+a passes ctrl+a through" 'pane.send_key {"key":"ctrl+a"}' \
    "$(keymap_action ctrl+a ctrl+a)"
  assert_eq "ctrl+a o opens the Sesh picker" 'sesh_picker {}' "$(keymap_action ctrl+a o)"
  local -a reply
  live_new wsmtest-prefix -- cat -v || { fail "live-prefix: rex new"; return }
  local s=$reply[1]
  live_show $s
  live_perform $s pane.send_key '{"key":"ctrl+a"}'
  sleep 0.3; rex send-key -s $s enter; sleep 0.5
  # The tty echoes ^A, then cat -v prints it: one key shows two ^A, a doubled key four.
  # Count only ^A: scrolling the app while the session is on screen types arrow keys.
  local out=$(rex capture -s $s --trim)
  assert_eq "one passthrough prints one ^A" 2 ${#${(f)"$(grep -o '\^A' <<<$out)"}}
  live_end
}

# AC-26. Sesh names sessions by the D-4 and D-21 rules on connect: the AC-4 sandbox config
# and fixture, connected in the user's Rex.
case_live-names() {
  live_init
  ws_sandbox; ws_registry; ws_render >/dev/null || { fail "live-names: render"; return }
  ws_fixture
  local -A want=(
    a a g/infrastructure infra b-old beta
    a/.claude/worktrees/eq-1-fix-x eq-1-a-fix-x
    a/.claude/worktrees/eq-1-fix-x-sp86 eq-1-a-fix-x-sp86
    g/infrastructure/.claude/worktrees/feature+EQ-2_y EQ-2-infra-y
    a/.claude/worktrees/t1 a/t1
  )
  local p
  for p in ${(k)want} infrastructure; do
    (( $(live_count ${want[$p]:-$p}) == 0 )) ||
      { fail "live-names: a session named ${want[$p]:-$p} already runs; close it and re-run"; return }
  done
  for p in ${(k)want}; do
    live_connect_sb $p
    assert_eq "live-names: ~/projects/$p is ${want[$p]}" ${want[$p]} "$REPLY"
  done
  rm -r $SB_HOME/.claude
  ws_render >/dev/null || { fail "live-names: render without workspace.sh"; return }
  live_connect_sb g/infrastructure
  assert_eq "live-names: no registry gives infrastructure" infrastructure "$REPLY"
  live_end
}

# live_connect_sb PATH — `sesh connect --background` on a sandbox ~/projects path with the
# sandbox config; REPLY is the label of the session it created, or empty.
live_connect_sb() {
  local before=$(live_ids); local -a reply
  ws_env REX_SERVER=$REX_SERVER REX_BLOCK=rex PATH=${commands[rex]:h}:${$(mise which sesh):h}:$SB_BASE_PATH -- \
    sesh connect --background $SB_HOME/projects/$1 >/dev/null
  live_since $before
  REPLY=
  (( $#reply == 1 )) && REPLY=$(live_label $reply[1])
}

# AC-6. A second connect to one worktree switches instead of creating, and agents cannot
# rename the session out from under Sesh (D-19 keeps rex.agents.names-sessions off).
case_live-connect() {
  live_init; live_fixture
  local dir=$LIVE_FIX/a/.claude/worktrees/t2 before=$(live_ids); local -a reply
  sesh connect --background $dir >/dev/null 2>&1
  sesh connect --background $dir >/dev/null 2>&1
  live_since $before
  assert_eq "live-connect: two connects create one session" 1 $#reply
  assert_eq "live-connect: one session labelled a/t2" 1 "$(live_count a/t2)"
  assert_eq "live-connect: agents do not rename sessions (D-19)" 0 \
    "$(defaults read com.superlogical.rex rex.agents.names-sessions 2>/dev/null)"
  live_end
}

# AC-7. Two tasks of one repo side by side; ctrl+a>v and ctrl+a>c open in the session's
# worktree even after `cd sub`; outside git, the split takes the pane's cwd.
case_live-cwd() {
  live_init; live_fixture
  local w a dir before s b blocks nb; local -a reply
  for w in t1 t2; do
    dir=$LIVE_FIX/a/.claude/worktrees/$w before=$(live_ids)
    sesh connect --background $dir >/dev/null 2>&1
    live_since $before
    (( $#reply == 1 )) || { fail "live-cwd: sesh created $#reply sessions for $w"; continue }
    s=$reply[1]
    assert_eq "live-cwd: session a/$w" a/$w "$(live_label $s)"
    b=$(live_first $s)
    live_wait $s $b cwd $dir >/dev/null
    live_sh $s $b 'cd sub'
    assert_eq "live-cwd: $w pane is in sub" $dir/sub "$(live_wait $s $b cwd $dir/sub)"
    for a in ws_split_right ws_new_tab; do
      blocks=$(live_blocks $s)
      live_do $a $s $b
      nb=$(live_new_block $s $blocks)
      [[ -n $nb ]] || { fail "live-cwd: $a made no block in $w"; continue }
      assert_eq "live-cwd: $a in $w starts in the worktree" $dir "$(live_wait $s $nb cwd $dir)"
    done
  done
  live_new wsmtest-cwd -c /tmp || { fail "live-cwd: rex new"; return }
  s=$reply[1] b=$reply[2] blocks=$(live_blocks $s)
  live_do ws_split_right $s $b
  nb=$(live_new_block $s $blocks)
  assert_eq "live-cwd: outside git the split takes the cwd" /private/tmp "$(live_wait $s $nb cwd /private/tmp)"
  live_end
}

# AC-8. ctrl+a>p three times: one scratch layer, same shell and state, rooted in the
# worktree; the tiled layout is untouched and hiding gives focus back.
case_live-scratch() {
  live_init; live_fixture
  local dir=$LIVE_FIX/a/.claude/worktrees/t1
  local -a reply
  live_new wsmtest-scratch -c $dir/sub || { fail "live-scratch: rex new"; return }
  local s=$reply[1] b=$reply[2] v sb pid
  live_wait $s $b cwd $dir/sub >/dev/null
  local tiled='[.windows[0].layers[] | select(.kind == "tiled") | .blocks[]] | length'
  local n0=$(live_view $s | jq $tiled)
  local scratch='[.windows[0].layers[] | select(.kind != "tiled" and any(.blocks[]; .label == "scratch"))]'
  live_do ws_float_scratch $s $b
  sb=$(live_view $s | jq -r "$scratch | .[0].blocks[0].block_id // empty")
  [[ -n $sb ]] || { fail "live-scratch: first toggle made no scratch layer"; live_end; return }
  assert_eq "live-scratch: cwd is the workspace root" $dir "$(live_wait $s $sb cwd $dir)"
  pid=$(live_proc $s $sb pid)
  live_sh $s $sb 'export WSMT_VAR=wsm42'
  sleep 0.3
  live_do ws_float_scratch $s $b
  v=$(live_view $s)
  assert_eq "live-scratch: second toggle minimizes" minimized "$(jq -r "$scratch | .[0].state" <<<$v)"
  assert_eq "live-scratch: hiding gives focus back" $b "$(jq -r '.windows[0].focused_block_id' <<<$v)"
  live_do ws_float_scratch $s $b
  v=$(live_view $s)
  assert_eq "live-scratch: one scratch layer" 1 "$(jq "$scratch | length" <<<$v)"
  # A layer with no state is normal; only minimized sets it.
  assert_eq "live-scratch: restored" normal "$(jq -r "$scratch | .[0].state // \"normal\"" <<<$v)"
  assert_eq "live-scratch: tiled blocks unchanged" $n0 "$(jq $tiled <<<$v)"
  assert_eq "live-scratch: same shell" $pid "$(live_proc $s $sb pid)"
  live_sh $s $sb 'echo "var=$WSMT_VAR"'
  sleep 0.5
  assert_match "live-scratch: exported variable kept" $'*\nvar=wsm42\n*' "$(rex capture -s $s -b $sb --trim)"
  live_end
}

# AC-9. LazyGit opens in the worktree root, not the pane's subdirectory; quick nvim opens
# ~/projects/notes.md from $HOME.
case_live-floats() {
  live_init; live_fixture
  local dir=$LIVE_FIX/a/.claude/worktrees/t1
  local -a reply
  live_new wsmtest-floats -c $dir/sub || { fail "live-floats: rex new"; return }
  local s=$reply[1] b=$reply[2] f fb
  local -A want=(edit $HOME git $dir)
  live_wait $s $b cwd $dir/sub >/dev/null
  for f in edit:nvim git:lazygit; do
    live_do ws_float_${f%:*} $s $b
    fb=$(live_view $s | jq -r --arg l ${f%:*} \
      '[.windows[0].layers[] | select(.kind != "tiled") | .blocks[] | select(.label == $l)][0].block_id // empty')
    [[ -n $fb ]] || { fail "live-floats: no ${f%:*} layer"; continue }
    assert_eq "live-floats: ${f%:*} runs ${f#*:}" ${f#*:} "$(live_wait $s $fb name ${f#*:})"
    assert_eq "live-floats: ${f%:*} cwd" $want[${f%:*}] "$(live_proc $s $fb cwd)"
  done
  live_end
}

# AC-24. ctrl+a>t renames a repo session to its worktree's Sesh name, leaves no probe,
# and the picker then switches to it; a second press or a non-worktree cwd does nothing.
case_live-adopt() {
  live_init; live_fixture
  local dir=$LIVE_FIX/a/.claude/worktrees/eq-1-fix-x name=eq-1-a-fix-x
  local -a reply
  (( $(live_count $name) == 0 )) || { fail "live-adopt: a session named $name already runs"; return }
  live_new wsmtest-adopt -c $LIVE_FIX/a || { fail "live-adopt: rex new"; return }
  local s=$reply[1] b=$reply[2] blocks nb a n before
  live_sh $s $b "cd $dir"
  live_wait $s $b cwd $dir >/dev/null
  n=$(live_n) before=$(live_ids)
  live_do ws_adopt_task $s $b
  live_since $before
  assert_eq "live-adopt: renamed to the Sesh name" $name "$(live_label $s)"
  assert_eq "live-adopt: no probe session left" 0 $#reply
  for a in ws_split_right ws_new_tab; do
    blocks=$(live_blocks $s)
    live_do $a $s $b
    nb=$(live_new_block $s $blocks)
    assert_eq "live-adopt: $a starts in the worktree" $dir "$(live_wait $s $nb cwd $dir)"
  done
  # Every session these steps might create is tracked, so a failure cannot leak one.
  before=$(live_ids)
  sesh connect --background $dir >/dev/null 2>&1
  live_since $before
  assert_eq "live-adopt: sesh connect switches to it" 0 $#reply
  before=$(live_ids)
  live_do ws_adopt_task $s $b
  live_since $before
  assert_eq "live-adopt: second press changes nothing" "$name 0" "$(live_label $s) $#reply"
  live_sh $s $b "cd $LIVE_FIX/a"
  live_wait $s $b cwd $LIVE_FIX/a >/dev/null
  rex api call session.set_label "{\"session_id\":\"$s\",\"label\":\"wsmtest-adopt\"}" >/dev/null
  before=$(live_ids)
  live_do ws_adopt_task $s $b
  live_since $before
  assert_eq "live-adopt: outside a worktree changes nothing" "wsmtest-adopt 0" "$(live_label $s) $#reply"
  live_end
}

t_run "$@"
t_done
