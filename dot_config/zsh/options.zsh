# Shell options and parameters for interactive shells (step 2 of dot_zshrc).

setopt extended_glob
setopt auto_menu complete_in_word always_to_end
unsetopt menu_complete flow_control

# 10 ms for multi-key sequences such as `\e\e` (sudo-command-line).
KEYTIMEOUT=1
WORDCHARS=''

POWERLEVEL9K_DISABLE_CONFIGURATION_WIZARD=true
