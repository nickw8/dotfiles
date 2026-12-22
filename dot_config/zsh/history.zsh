# Native history (step 2 of dot_zshrc). Atuin keeps its own database and owns ^R; this
# file feeds Up/Down and autosuggestions. ~/.zsh_history is only ever read, to seed.

HISTFILE=${XDG_STATE_HOME:-$HOME/.local/state}/zsh/history
[[ -d $HISTFILE:h ]] || mkdir -p $HISTFILE:h
[[ -e $HISTFILE || ! -r $HOME/.zsh_history ]] || cp -p $HOME/.zsh_history $HISTFILE

HISTSIZE=100000
SAVEHIST=100000

setopt extended_history inc_append_history hist_ignore_space hist_ignore_dups hist_reduce_blanks
