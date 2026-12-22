# Rarely used functions live one per file in functions/ and load on first call.
fpath=($zsh_config/functions $fpath)
autoload -Uz $zsh_config/functions/*(N.:t)
