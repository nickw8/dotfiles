# tests/zsh/lib.zsh — shared harness for tests/zsh/*.zsh. Source it; never run it.
#
# Every test runs against a sandbox HOME rendered from this chezmoi source, never the
# real HOME: the real one has live history, atuin and credentials (spec D-2, D-14).
#
#   sb_render              render the source into $SB_HOME (scripts never run)
#   sb_zsh [VAR=v]... -- ARGS   run zsh in the sandbox with a clean environment
#   ok / fail / assert_eq / assert_match / t_done   plain assertions; t_done exits

setopt no_unset pipe_fail extended_glob

typeset -g T_DIR=${${(%):-%x}:A:h}
typeset -g REPO=${T_DIR:h:h}
typeset -g MOCK_BIN=$T_DIR/mock-bin
typeset -gi T_FAILS=0 T_PASSES=0

# Baseline PATH the sandbox starts from: system dirs plus Homebrew, as a fresh login has.
typeset -g SB_BASE_PATH=/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/opt/homebrew/sbin:/usr/local/bin

ok()   { (( ++T_PASSES )); print -r -- "ok   - $1"; }
fail() { (( ++T_FAILS ));  print -r -- "FAIL - $1${2:+: $2}"; }

assert_eq() {  # name expected actual
  if [[ $2 == "$3" ]]; then ok "$1"; else fail "$1" "expected [$2] got [$3]"; fi
}
assert_match() {  # name pattern actual
  if [[ $3 == ${~2} ]]; then ok "$1"; else fail "$1" "[$3] does not match [$2]"; fi
}

t_done() {
  print -r -- "# $T_PASSES passed, $T_FAILS failed"
  (( T_FAILS == 0 ))
  exit $?
}

# sb_render [SOURCE_DIR] — sets SB (scratch root) and SB_HOME. Scripts are excluded so the
# run_before_ check never recurses, and the config carries dummy data, not real secrets.
sb_render() {
  local src=${1:-$REPO}
  SB=$(mktemp -d "${TMPDIR:-/tmp}/zsh-sb.XXXXXX")
  SB_HOME=$SB/home
  mkdir -p $SB_HOME
  print -r -- $'[data]\natlassianEmail = "sandbox@example.invalid"\natlassianApiToken = "sandbox"' \
    > $SB/chezmoi.toml
  chezmoi apply --source $src --destination $SB_HOME --config $SB/chezmoi.toml \
    --persistent-state $SB/state.boltdb --exclude scripts --no-tty --force
  # zshexit, not trap EXIT: a trap set inside a function fires when the function returns.
  zshexit_functions+=(sb_cleanup)
}
sb_cleanup() { [[ -n ${SB-} ]] && rm -rf -- $SB }

# sb_zsh [VAR=value]... -- zsh-args — clean environment, sandbox HOME.
sb_zsh() {
  local -a extra
  while (( $# )) && [[ $1 != -- ]]; do extra+=$1; shift; done
  shift
  env -i HOME=$SB_HOME USER=${USER:-test} LOGNAME=${USER:-test} TERM=xterm-256color \
    TMPDIR=${TMPDIR:-/tmp} PATH=$SB_BASE_PATH $extra zsh "$@"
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
# past the child's exit, so `script` never forwards an early EOF.
pty_run() {
  local answer=$1; shift
  local -a cmd
  if [[ $OSTYPE == darwin* ]]; then cmd=(script -q /dev/null "$@")
  else cmd=(script -qec "${(j: :)${(q)@}}" /dev/null); fi
  $cmd < <(print -r -- $answer; sleep 3) | tr -d '\r'
}
