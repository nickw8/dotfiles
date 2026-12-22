# Plugins and tool integrations, in load order (dot_zshrc). Each is one named file.

# Oh My Zsh git plugin caches `git version` here.
export ZSH_CACHE_DIR=${XDG_CACHE_HOME:-$HOME/.cache}/zsh

# fzf-tab: after compinit, before anything that wraps widgets.
source $zsh_plugins/fzf-tab/fzf-tab.plugin.zsh

[[ -r $zsh_vendors/zoxide.zsh ]] && source $zsh_vendors/zoxide.zsh
[[ -r $zsh_vendors/atuin.zsh ]] && source $zsh_vendors/atuin.zsh
# After atuin init, which sets its own strategy: no atuin process per keystroke.
ZSH_AUTOSUGGEST_STRATEGY=(history completion)

source $zsh_plugins/ohmyzsh/lib/git.zsh
# The git plugin forks `git version` on every start when git is macOS /usr/bin/git
# (~6 ms); it only feeds is-at-least alias choices. Answer it from a daily cache.
() {
  local cache=$ZSH_CACHE_DIR/git-version-output
  [[ -n $cache(#qNm-1) ]] || command git version >| $cache 2>/dev/null
  git() { [[ $1 == version ]] && print -r -- "$(<$cache)" }
  source $zsh_plugins/ohmyzsh/plugins/git/git.plugin.zsh
  unfunction git
}
source $zsh_plugins/ohmyzsh/plugins/sudo/sudo.plugin.zsh
# macOS has no command-not-found handler.
[[ $OSTYPE == darwin* ]] || source $zsh_plugins/ohmyzsh/plugins/command-not-found/command-not-found.plugin.zsh

# Highlighting, then autosuggestions: both wrap widgets, autosuggestions must wrap last.
source $zsh_plugins/fast-syntax-highlighting/fast-syntax-highlighting.plugin.zsh
ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE=50
# Bind widgets once, not on every precmd; keys.zsh binds after this file (spec D-8).
ZSH_AUTOSUGGEST_MANUAL_REBIND=1
source $zsh_plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
