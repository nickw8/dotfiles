# fpath, compinit and carapace (dot_zshrc). compinit runs once, here.

fpath=(
  /opt/homebrew/share/zsh/site-functions(N/)
  ${XDG_DATA_HOME:-$HOME/.local/share}/zsh/site-functions(N/)
  $fpath
)

zmodload -i zsh/complist

zstyle ':completion:*:*:*:*:*' menu select
zstyle ':completion:*' matcher-list 'm:{[:lower:][:upper:]}={[:upper:][:lower:]}' 'r:|=*' 'l:|=* r:|=*'
zstyle ':completion:*' special-dirs true
zstyle ':completion:*' list-colors ''
zstyle ':completion:*:*:kill:*:processes' list-colors '=(#b) #([0-9]#) ([0-9a-z-]#)*=01;34=0=01'
zstyle ':completion:*:*:*:*:processes' command "ps -u $USERNAME -o pid,user,comm -w -w"
zstyle ':completion:*:cd:*' tag-order local-directories directory-stack path-directories
zstyle ':completion:*' use-cache yes
zstyle ':completion:*' cache-path ${XDG_CACHE_HOME:-$HOME/.cache}/zsh/compcache
zstyle ':completion:*:*:*:users' ignored-patterns \
  adm amanda apache at avahi avahi-autoipd beaglidx bin cacti canna \
  clamav daemon dbus distcache dnsmasq dovecot fax ftp games gdm \
  gkrellmd gopher hacluster haldaemon halt hsqldb ident junkbust kdm \
  ldap lp mail mailman mailnull man messagebus mldonkey mysql nagios \
  named netdump news nfsnobody nobody nscd ntp nut nx obsrun openvpn \
  operator pcap polkitd postfix postgres privoxy pulse pvm quagga radvd \
  rpc rpcuser rpm rtkit scard shutdown squid sshd statd svn sync tftp \
  usbmux uucp vcsa wwwrun xfs '_*'
zstyle '*' single-ignored show

# compinit once, with its security check (no -C/-u). It rebuilds the dump itself when
# the number of fpath completion files or the zsh version changes; the compiled dump
# follows, and `source` prefers the .zwc.
() {
  local dump=${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump
  [[ -d $dump:h ]] || mkdir -p $dump:h
  autoload -Uz compinit
  compinit -d $dump
  [[ $dump.zwc -nt $dump ]] || zcompile -R -- $dump.zwc $dump
}

# carapace registers its completers with compdef, so it needs compinit first. Its
# excludes and bridges are fixed when vendors/carapace.zsh is generated
# (dot_local/bin/executable_dotfiles-refresh-shell-assets), not here.
[[ -r $zsh_vendors/carapace.zsh ]] && source $zsh_vendors/carapace.zsh
