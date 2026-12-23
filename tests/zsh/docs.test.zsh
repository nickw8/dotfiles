#!/usr/bin/env zsh
# AC-22: the startup docs match the code. docs/architecture/zsh-startup.md lists the files
# .zshrc sources in their real order (so does page 1 of diagrams/zsh-startup.drawio), its plugin and key-binding matrices match plugins.zsh
# and keys.zsh, AGENTS.md has the rollback section and the patterns index has a zsh module.
# Usage: zsh tests/zsh/docs.test.zsh
source ${0:A:h}/lib.zsh

DOC=$REPO/docs/architecture/zsh-startup.md
CFG=$REPO/dot_config/zsh

# section FILE TITLE — the text under "## TITLE", up to the next "## " heading.
section() {
  local line on=0
  while IFS= read -r line; do
    if [[ $line == '## '* ]]; then [[ $line == "## $2" ]] && on=1 || on=0; continue; fi
    (( on )) && print -r -- $line
  done < $1
}

# seq_tokens — the startup steps in TEXT on stdin, in order: the instant prompt, each
# dot_config/zsh file and mise activation. Repeats on adjacent lines collapse.
seq_tokens() {
  local line last= t
  while IFS= read -r line; do
    [[ $line == [[:space:]]#'#'* ]] && continue
    line=${line//\$zsh_config\//dot_config/zsh/}
    for t in ${(M)${(z)line}:#*(p10k-instant-prompt|dot_config/zsh/*.zsh|mise activate zsh)*}; do
      case $t in
        *p10k-instant-prompt*) t=instant-prompt ;;
        *mise\ activate\ zsh*) t=mise-activate ;;
        *) t=${${(M)t##*dot_config/zsh/*.zsh}##*(\`|\$|\")}; t=dot_config/zsh/${t#*dot_config/zsh/} ;;
      esac
      [[ $t == $last ]] || print -r -- $t
      last=$t
    done
  done
}

# Startup sequence: same steps, same order, as dot_zshrc.
local -a doc_seq=(${(f)"$(section $DOC 'Startup sequence' | seq_tokens)"})
local -a rc_seq=(${(f)"$(seq_tokens < $REPO/dot_zshrc)"})
(( $#rc_seq > 10 )) && ok "dot_zshrc has ${#rc_seq} startup steps" || fail "dot_zshrc steps parsed" "${#rc_seq}"
assert_eq "zsh-startup.md sequence matches dot_zshrc order" "${(j: > :)rc_seq}" "${(j: > :)doc_seq}"

# Diagram page 1: same steps, same order. DRAWIO= points it at another copy (a mutation check).
DRAWIO=${DRAWIO:-$REPO/docs/architecture/diagrams/zsh-startup.drawio}
# drawio_labels FILE — the cell labels of the first page, in document order, HTML stripped.
drawio_labels() {
  local s=$(<$1) v
  s=${${s#*<diagram }%%</diagram>*}
  while [[ $s =~ ' value="([^"]*)"' ]]; do
    v=${match[1]//&amp;/&}
    v=${${${${v//&lt;/<}//&gt;/>}//&quot;/\"}//&#10;/$'\n'}
    v=${v//<br>/$'\n'}
    print -r -- ${v//<[^>]#>/}
    s=${s[MEND+1,-1]}
  done
}
if [[ -f $DRAWIO ]]; then
  local -a dia_seq=(${(f)"$(drawio_labels $DRAWIO | seq_tokens)"})
  assert_eq "zsh-startup.drawio page 1 matches dot_zshrc order" "${(j: > :)rc_seq}" "${(j: > :)dia_seq}"
else
  fail "zsh-startup.drawio exists" $DRAWIO
fi

local f
for f in ${doc_seq:#(instant-prompt|mise-activate)}; do
  [[ -f $REPO/$f ]] && ok "$f exists" || fail "$f exists"
done

# Plugin matrix: the source column, in plugins.zsh order.
local -a doc_plugins=() rc_plugins=()
local line
while IFS= read -r line; do
  [[ $line == '| '[0-9]* ]] || continue
  doc_plugins+=(${${(s:|:)line}[2]//[[:space:]\`]/})
done < <(section $DOC 'Plugin and integration ownership')
while IFS= read -r line; do
  [[ $line =~ 'source \$zsh_(plugins|vendors)/([^ ]+)' ]] || continue
  [[ $match[1] == vendors ]] && rc_plugins+=vendors/$match[2] || rc_plugins+=$match[2]
done < $CFG/plugins.zsh
(( $#rc_plugins > 5 )) && ok "plugins.zsh sources ${#rc_plugins} files" || fail "plugins.zsh parsed" "${#rc_plugins}"
assert_eq "plugin matrix matches plugins.zsh order" "${(j: > :)rc_plugins}" "${(j: > :)doc_plugins}"
local p
for p in ${rc_plugins:#vendors/*}; do
  assert_match "${p%%/*} is pinned in .chezmoiexternal.toml" \
    "*\[\".local/share/zsh/plugins/${p%%/*}\"\]*" "$(<$REPO/.chezmoiexternal.toml)"
done

# Key-binding matrix: exactly the main/viins bindings keys.zsh sets.
local -a doc_keys=() rc_keys=()
while IFS= read -r line; do
  [[ $line =~ '^\| `([^`]+)` \| `([^`]+)` \|' ]] && doc_keys+="$match[1] $match[2]"
done < <(section $DOC 'Key bindings')
while IFS= read -r line; do
  [[ $line =~ "bindkey -M \\\$km '([^']+)' +([^ ]+)" ]] && rc_keys+="$match[1] $match[2]"
done < $CFG/keys.zsh
(( $#rc_keys > 5 )) && ok "keys.zsh sets ${#rc_keys} bindings" || fail "keys.zsh parsed" "${#rc_keys}"
assert_eq "key matrix matches keys.zsh" "${(oj:, :)rc_keys}" "${(oj:, :)doc_keys}"

# Rollback section and the patterns row.
local agents=$(section $REPO/AGENTS.md 'zsh rollback and emergency shell')
assert_match "AGENTS.md: emergency shell" '*/bin/zsh -f*' "$agents"
assert_match "AGENTS.md: per-commit revert" '*git revert <sha> && chezmoi apply*' "$agents"
assert_match "AGENTS.md: history restore" '*~/.zsh_history*' "$agents"
local idx=$(<$REPO/docs/patterns/index.yml)
assert_match "patterns index has a zsh module row" $'*\n- concern: zsh module\n*' "$idx"
local ex=${${(M)${(f)idx}:#  example: dot_config/zsh/*}#  example: }
[[ -n $ex && -f $REPO/$ex ]] && ok "zsh module example exists ($ex)" || fail "zsh module example exists" "[$ex]"

t_done
