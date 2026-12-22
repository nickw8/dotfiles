#!/usr/bin/env zsh
# Interactive startup in the sandbox. Usage: zsh tests/zsh/startup.test.zsh [case...]
#   guards — AC-3: guard functions exist on the first command
source ${0:A:h}/lib.zsh
sb_render >/dev/null

# ponytail: Zinit still loads plugins until Task 3; clone the installed copy into the
# sandbox so an interactive start never fetches. Delete with Zinit.
if [[ -d $HOME/.local/share/zsh/zinit ]]; then
  mkdir -p $SB_HOME/.local/share/zsh
  cp -Rc $HOME/.local/share/zsh/zinit $SB_HOME/.local/share/zsh/ 2>/dev/null ||
    cp -R $HOME/.local/share/zsh/zinit $SB_HOME/.local/share/zsh/
fi

case_guards() {
  local out t
  out=$(sb_zsh -- -i -c 'whence -w kubectl terraform liquibase ku' 2>/dev/null)
  for t in kubectl terraform liquibase ku; do
    assert_match "first command: $t is the guard function" "*$t: function*" "$out"
  done
}

for c in ${@:-guards}; do case_$c; done
t_done
