#!/bin/bash

# Enable bash completion
if [[ -f /usr/share/bash-completion/bash_completion ]]; then
  # shellcheck disable=SC1091  # ships with bash-completion, not with this repo
  . /usr/share/bash-completion/bash_completion
fi

# Enable zoxide
if command -v zoxide >/dev/null 2>&1; then
  eval "$(zoxide init --cmd cd bash)"
fi

# Enable fzf
if command -v fzf >/dev/null 2>&1; then
  eval "$(fzf --bash)"
fi

# enable startship
if command -v starship >/dev/null 2>&1; then
  eval "$(starship init bash)"
fi

# Hitory configuration
HISTSIZE=10000
HISTFILESIZE=20000
HISTCONTROL=ignoreboth
shopt -s histappend
shopt -s checkwinsize
PS1='[\u@\h \W]\$ '

# lsd reads ls flags, so ls stays ls with nicer output.
alias ls='lsd'
alias ffile='~/.local/bin/search.sh'
alias fany='~/.local/bin/search-by-keyword.sh'

# networking
alias wifi='~/.local/bin/wifi.sh'

# cpu mode
alias cpu='~/.local/bin/toggle-cpu-mode.sh'

# hyprsimple management (legacy)
alias hyprsimple-update='~/.local/bin/hyprsimple-update.sh'
alias hyprsimple-migrate='~/.local/bin/hyprsimple-migrate.sh'
alias hyprsimple-refresh-config='~/.local/bin/hyprsimple-refresh-config.sh'
alias hyprsimple-debug='~/.local/bin/hyprsimple-debug.sh'

# fajr management (Hyprsimple Fajr branding)
alias fajr-update='~/.local/bin/fajr-update.sh'
alias fajr-migrate='~/.local/bin/fajr-migrate.sh'
alias fajr-debug='~/.local/bin/fajr-debug.sh'
alias fajr-plugin='~/.local/bin/fajr-plugin'
alias fajr-refresh-config='~/.local/bin/hyprsimple-refresh-config.sh'
alias fajr-session='~/.local/bin/hyprsimple-session.sh'
alias fajr-network-setup='~/.local/bin/hyprsimple-network-setup.sh'
alias fajr-restart-bar='~/.local/bin/hyprsimple-restart-bar.sh'
alias fajr-theme-picker='~/.local/bin/hyprsimple-theme-picker.sh'
alias fajr-new-theme='~/.local/bin/fajr-new-theme.sh'
alias fajr-commands='~/.local/bin/fajr-commands.sh'
alias fajr-record-menu='~/.local/bin/hyprsimple-record-menu.sh'
alias fajr-clipboard-menu='~/.local/bin/hyprsimple-clipboard-menu.sh'
alias fajr-uninstall='~/.local/bin/hyprsimple-uninstall.sh'
alias fajr-extras='~/.local/share/hyprsimple/bin/fajr-extras'
