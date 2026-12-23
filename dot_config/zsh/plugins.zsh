# Plugins and tool integrations, in load order (dot_zshrc). Each is one named file.

# One picker look, defined once, for fzf-tab and zoxide's `cd x<Space><Tab>`: zoxide's own.
# fzf-tab appends fzf-flags last, so they override its computed --height.
_picker_look=(--layout=reverse --border=sharp --height=45% --info=inline)
zstyle ':fzf-tab:*' fzf-flags $_picker_look '--header=↑↓ move · Enter select · / select and continue · F1/F2 group'
# _ZO_FZF_OPTS replaces all of zoxide's fzf flags, so it restates its 0.11.0 defaults.
export _ZO_FZF_OPTS="$_picker_look --exact --no-sort --cycle --keep-right --exit-0 --tabstop=1 \
--bind=ctrl-z:ignore,btab:up,tab:down --preview='\command -p ls -Cp {2..}' --preview-window=down,30%,sharp \
--header='Tab/↑↓ move · Enter cd · Esc cancel'"
unset _picker_look

# fzf-tab: after compinit, before anything that wraps widgets.
source $zsh_plugins/fzf-tab/fzf-tab.plugin.zsh

[[ -r $zsh_vendors/zoxide.zsh ]] && source $zsh_vendors/zoxide.zsh
[[ -r $zsh_vendors/atuin.zsh ]] && source $zsh_vendors/atuin.zsh
# After atuin init, which sets its own strategy: no atuin process per keystroke.
ZSH_AUTOSUGGEST_STRATEGY=(history completion)

source $zsh_plugins/ohmyzsh/lib/git.zsh
# The git plugin forks `git version` at startup (~6 ms; no git calls at startup, AC-12),
# only to pick aliases with is-at-least 2.8, 2.13 and 2.30. Answer it with 2.30, which
# every supported git meets. With a git function defined, the plugin skips its own cache.
# ponytail: fixed floor; raise it if a plugin bump adds a newer is-at-least check.
git() { [[ $1 == version ]] && print -r -- 'git version 2.30.0' }
source $zsh_plugins/ohmyzsh/plugins/git/git.plugin.zsh
unfunction git
source $zsh_plugins/ohmyzsh/plugins/sudo/sudo.plugin.zsh
# macOS has no command-not-found handler.
[[ $OSTYPE == darwin* ]] || source $zsh_plugins/ohmyzsh/plugins/command-not-found/command-not-found.plugin.zsh

# Highlighting, then autosuggestions: both wrap widgets, autosuggestions must wrap last.
# A start whose work dir lacks secondary_theme.zsh curls it from GitHub (AC-12: no
# network at startup); link the copy the pinned archive ships instead.
FAST_WORK_DIR=${XDG_CACHE_HOME:-$HOME/.cache}/fsh
[[ -e $FAST_WORK_DIR/secondary_theme.zsh ]] || { mkdir -p $FAST_WORK_DIR &&
  ln -s $zsh_plugins/fast-syntax-highlighting/share/free_theme.zsh $FAST_WORK_DIR/secondary_theme.zsh }
source $zsh_plugins/fast-syntax-highlighting/fast-syntax-highlighting.plugin.zsh
ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE=50
# Bind widgets once, not on every precmd; keys.zsh binds after this file (spec D-8).
ZSH_AUTOSUGGEST_MANUAL_REBIND=1
source $zsh_plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
