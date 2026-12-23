# tests/zsh/lib.zsh — shared harness for tests/zsh/*.zsh. Source it; never run it.
#
# Every test runs against a sandbox HOME rendered from this chezmoi source, never the
# real HOME: the real one has live history, atuin and credentials (spec D-2, D-14).
#
#   sb_render              render the source into $SB_HOME (scripts never run)
#   sb_env [VAR=v]... -- CMD    run CMD in the sandbox with a clean environment
#   sb_cmd [VAR=v]... -- CMD    set reply to that argv (for pty_run)
#   sb_zsh [VAR=v]... -- ARGS   sb_env ... -- zsh ARGS
#   sb_vendors             generate the tool integrations from the host binaries
#   sb_zcompile            run the apply-time zcompile script in the sandbox
#   ok / fail / assert_eq / assert_match   plain assertions
#   t_run CASE... / t_done                 run case_<name>s; t_done exits

setopt no_unset pipe_fail extended_glob

typeset -g T_DIR=${${(%):-%x}:A:h}
typeset -g REPO=${T_DIR:h:h}
typeset -g MOCK_BIN=$T_DIR/mock-bin
typeset -gi T_FAILS=0 T_PASSES=0

# Baseline PATH the sandbox starts from: system dirs plus Homebrew, as a fresh login has.
typeset -g SB_BASE_PATH=/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/opt/homebrew/sbin:/usr/local/bin

# The sandbox activates mise as real use does, against the host's installed tools
# (MISE_DATA_DIR) so nothing is downloaded. hook-env only reads it; config, state and
# cache stay in the sandbox HOME.
typeset -g HOST_MISE_DATA=${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}

ok()   { (( ++T_PASSES )); print -r -- "ok   - $1"; }
fail() { (( ++T_FAILS ));  print -r -- "FAIL - $1${2:+: $2}"; }

assert_eq() {  # name expected actual
  if [[ $2 == "$3" ]]; then ok "$1"; else fail "$1" "expected [$2] got [$3]"; fi
}
assert_match() {  # name pattern actual
  if [[ $3 == ${~2} ]]; then ok "$1"; else fail "$1" "[$3] does not match [$2]"; fi
}

# t_run CASE... — runs case_<name> for each; an unknown name fails instead of passing.
t_run() {
  local c
  for c; do
    if (( $+functions[case_$c] )); then case_$c; else fail "unknown case [$c]"; fi
  done
}

t_done() {
  (( T_PASSES + T_FAILS )) || fail "no assertion ran"
  print -r -- "# $T_PASSES passed, $T_FAILS failed"
  (( T_FAILS == 0 ))
  exit $?
}

# sb_config FILE — a chezmoi config with dummy values for every key the templates read,
# never real secrets. It carries both the Atlassian keys and the eq-recovery keys
# (chore/dotfiles-sync), so the sandbox renders whichever branch merges first.
sb_config() {
  print -r -- '[data]
atlassianEmail = "sandbox@example.invalid"
atlassianApiToken = "sandbox"
awsRecoveryStartUrl = "https://sandbox.invalid/start"
awsRecoveryMgmtAccountId = "000000000000"
awsRecoveryVaultAccountId = "000000000000"' >| $1
}

# sb_copy_source DEST — a scratch copy of this source: tracked and untracked files, not
# ignored ones.
sb_copy_source() {
  mkdir -p $1 &&
    git -C $REPO ls-files -coz --exclude-standard | (cd $REPO && xargs -0 tar cf -) | tar xf - -C $1
}

# sb_render [SOURCE_DIR] — sets SB (scratch root) and SB_HOME. Scripts are excluded so the
# run_before_ check never recurses, and the config carries dummy data, not real secrets.
sb_render() {
  local src=${1:-$REPO}
  SB=$(mktemp -d "${TMPDIR:-/tmp}/zsh-sb.XXXXXX")
  SB_HOME=$SB/home
  mkdir -p $SB_HOME
  sb_config $SB/chezmoi.toml
  # A failed render must fail the caller: otherwise check.zsh parses no files and passes.
  chezmoi apply --source $src --destination $SB_HOME --config $SB/chezmoi.toml \
    --persistent-state $SB/state.boltdb --exclude scripts --no-tty --force || return 1
  # .zshenv puts ~/.local/share/mise/shims on PATH; point it at the host shims.
  mkdir -p $SB_HOME/.local/share/mise
  ln -s $HOST_MISE_DATA/shims $SB_HOME/.local/share/mise/shims
  # mise itself may live in the host ~/.local/bin, which is not on SB_BASE_PATH.
  [[ -n ${commands[mise]-} && ! -e $SB_HOME/.local/bin/mise ]] &&
    mkdir -p $SB_HOME/.local/bin && ln -s ${commands[mise]} $SB_HOME/.local/bin/mise
  # zshexit, not trap EXIT: a trap set inside a function fires when the function returns.
  zshexit_functions+=(sb_cleanup)
}
sb_cleanup() { [[ -n ${SB-} ]] && rm -rf -- $SB }

# sb_cmd [VAR=value]... -- CMD... — sets reply to the argv sb_env runs, for wrappers
# such as pty_run that need an external command.
sb_cmd() {
  local -a extra
  while (( $# )) && [[ $1 != -- ]]; do extra+=$1; shift; done
  shift
  reply=(env -i HOME=$SB_HOME USER=${USER:-test} LOGNAME=${USER:-test} TERM=xterm-256color
    TMPDIR=${TMPDIR:-/tmp} PATH=$SB_BASE_PATH MISE_DATA_DIR=$HOST_MISE_DATA $extra "$@")
}

# sb_env [VAR=value]... -- CMD... — clean environment, sandbox HOME, run from it: a cwd
# under the host HOME would let mise read the host config as an untrusted project config.
sb_env() { local -a reply; sb_cmd "$@"; ( cd $SB_HOME && $reply ) }

# sb_zsh [VAR=value]... -- zsh-args
sb_zsh() {
  local -a extra
  while (( $# )) && [[ $1 != -- ]]; do extra+=$1; shift; done
  shift
  sb_env $extra -- zsh "$@"
}

# sb_vendors — the sandbox has no tool integrations until this runs: it generates
# carapace, atuin, zoxide and k9s through the deployed dotfiles-refresh-shell-assets, and
# _mise, from the host binaries (`mise which`). A missing tool fails loudly.
sb_vendors() {
  local t bin
  local -a dirs
  for t in carapace atuin zoxide k9s; do
    bin=$(mise which $t 2>/dev/null)
    [[ -x $bin ]] || { print -ru2 -- "sb_vendors: $t not installed (mise which $t)"; return 1 }
    dirs+=${bin:h}
  done
  for t in carapace atuin zoxide k9s; do
    sb_env PATH=${(j.:.)dirs}:$SB_BASE_PATH -- \
      sh $SB_HOME/.local/bin/dotfiles-refresh-shell-assets $t \
      || { print -ru2 -- "sb_vendors: refresh $t failed"; return 1 }
  done
  mise completion zsh >| $SB_HOME/.local/share/zsh/site-functions/_mise \
    || { print -ru2 -- "sb_vendors: mise completion zsh failed"; return 1 }
}

# sb_zcompile — run the apply-time zcompile script (spec D-17) in the sandbox, as
# `chezmoi apply` would after sb_render (which excludes scripts). Prints its output.
sb_zcompile() {
  chezmoi execute-template --source $REPO --config $SB/chezmoi.toml --no-tty \
    < $REPO/.chezmoiscripts/run_onchange_after_20-zsh-zcompile.sh.tmpl >| $SB/zcompile.zsh &&
    sb_env -- zsh $SB/zcompile.zsh
}

# The zsh files the source deploys, relative to the sandbox HOME.
sb_zsh_files() {
  print -rl -- $SB_HOME/{.zshenv,.zprofile,.zshrc,.p10k.zsh}(N) $SB_HOME/.config/zsh/**/*.zsh(N)
}

# zsh_parse FILE — syntax check that executes nothing. Stricter than `zsh -n`, which
# skips typeset under no_exec and so rejects valid `typeset -A x; x=([k]=v)`: the file
# becomes a function body, which zsh parses in full without running it.
zsh_parse() {
  ( emulate -R zsh; eval "__zsh_parse() {"$'\n'"$(<$1)"$'\n'"}" )
}

# pty_run ANSWER CMD... — run CMD on a pseudo-terminal (as zsh-bench does), with ANSWER
# typed at it, so a `read </dev/tty` gets ANSWER instead of blocking on a real terminal.
# Prints the terminal output, CRs stripped. Stdin is a process substitution kept open
# past the child's exit, so `script` never forwards an early EOF. With PTY_DELAY=<secs>,
# ANSWER is typed one key at a time after a 1 s start-up wait, so zle sees each keystroke.
pty_run() {
  local answer=$1; shift
  local -a reply; pty_script "$@"
  $reply < <(pty_feed $answer; sleep 3) | tr -d '\r'
}
# pty_script CMD... — sets reply to the `script` argv that runs CMD on a pseudo-terminal
# (BSD and util-linux `script` take the command differently).
pty_script() {
  if [[ $OSTYPE == darwin* ]]; then reply=(script -q /dev/null "$@")
  else reply=(script -qec "${(j: :)${(q)@}}" /dev/null); fi
}
# pty_keys DELAY KEY... -- CMD... — pty_run, but each KEY is written whole, DELAY seconds
# apart, after a start-up wait of PTY_START seconds (default 1). An escape sequence is one KEY, so zle never
# sees it split by a delay longer than KEYTIMEOUT. Empty KEYs are skipped.
pty_keys() {
  local delay=$1 k; shift
  local -a keys reply
  while (( $# )) && [[ $1 != -- ]]; do keys+=("$1"); shift; done
  shift
  pty_script "$@"
  $reply < <(sleep ${PTY_START:-1}; for k in "${keys[@]}"; do [[ -n $k ]] || continue
    print -rn -- "$k"; sleep $delay; done; sleep 3) | tr -d '\r'
}
pty_feed() {
  if [[ -z ${PTY_DELAY-} ]]; then print -r -- $1; return; fi
  local i
  sleep 1
  for (( i = 1; i <= $#1; i++ )); do print -rn -- "${1[i]}"; sleep $PTY_DELAY; done
  print
}
