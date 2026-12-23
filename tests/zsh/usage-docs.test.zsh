#!/usr/bin/env zsh
# AC-6: the usage docs exist, README.md links each one, and they match the config: every
# keys.zsh binding is in zsh.md's key table, every picker hint key from plugins.zsh is in
# pickers.md, each doc links an upstream URL and its relative links resolve.
# Usage: zsh tests/zsh/usage-docs.test.zsh
source ${0:A:h}/lib.zsh

USAGE=$REPO/docs/usage
CFG=$REPO/dot_config/zsh
local readme=$(<$REPO/README.md) doc text link line

for doc in zsh mise atuin pickers completion; do
  [[ -f $USAGE/$doc.md ]] && ok "$doc.md exists" || { fail "$doc.md exists"; continue }
  [[ $readme == *"](docs/usage/$doc.md)"* ]] && ok "README.md links $doc.md" || fail "README.md links $doc.md"
  text=$(<$USAGE/$doc.md)
  assert_match "$doc.md links upstream docs" '*https://*' "$text"
  for link in ${(f)"$(print -r -- $text | grep -o '](\([^)h#][^)]*\))' | sed 's/^](//; s/)$//')"}; do
    [[ -e $USAGE/$link ]] && ok "$doc.md link $link resolves" || fail "$doc.md link resolves" $link
  done
done

# Key table: exactly the main/viins bindings keys.zsh sets.
local -a doc_keys=() rc_keys=()
while IFS= read -r line; do
  [[ $line =~ '^\| `([^`]+)` \| `([^`]+)` \|' ]] && doc_keys+="$match[1] $match[2]"
done < <(awk '/^## /{on = ($0 == "## Key bindings"); next} on' $USAGE/zsh.md)
while IFS= read -r line; do
  [[ $line =~ "bindkey -M \\\$km '([^']+)' +([^ ]+)" ]] && rc_keys+="$match[1] $match[2]"
done < $CFG/keys.zsh
(( $#rc_keys > 5 )) && ok "keys.zsh sets ${#rc_keys} bindings" || fail "keys.zsh parsed" "${#rc_keys}"
assert_eq "zsh.md key table matches keys.zsh" "${(oj:, :)rc_keys}" "${(oj:, :)doc_keys}"

# Picker hints: the first word of each `·`-separated hint in a --header is a key.
local -a hint_keys=()
local hdr part
for hdr in ${(f)"$(grep -o -- "--header=[^\"]*" $CFG/plugins.zsh)"}; do
  hdr=${${hdr#--header=}//\'/}
  for part in ${(s: · :)hdr}; do hint_keys+=${part%% *}; done
done
(( $#hint_keys >= 7 )) && ok "plugins.zsh headers name ${#hint_keys} keys" || fail "headers parsed" "$hint_keys"
text=$(<$USAGE/pickers.md)
local k
for k in ${(u)hint_keys}; do
  assert_match "pickers.md names hint key $k" "*\`$k\`*" "$text"
done

t_done
