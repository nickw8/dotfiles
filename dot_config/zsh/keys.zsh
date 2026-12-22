# Every key binding, set here once, after every plugin that defines the widgets
# (dot_zshrc). Plugins that bind on load (fzf-tab, sudo) are re-bound here so this file
# is the single owner. main is linked to viins when EDITOR is vi-like, so both get them.

autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search

() {
  local km
  for km in main viins; do
    bindkey -M $km '^R'   atuin-search
    bindkey -M $km '^[[A' up-line-or-beginning-search
    bindkey -M $km '^[OA' up-line-or-beginning-search
    bindkey -M $km '^[[B' down-line-or-beginning-search
    bindkey -M $km '^[OB' down-line-or-beginning-search
    bindkey -M $km '^ '   autosuggest-accept
    bindkey -M $km '^_'   autosuggest-execute
    bindkey -M $km '^I'   fzf-tab-complete
    bindkey -M $km '\e\e' sudo-command-line
  done
}

bindkey -M menuselect '^o' accept-and-infer-next-history
