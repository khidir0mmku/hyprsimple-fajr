#!/bin/zsh

# Enable zoxide (smart cd) — replaces `cd`
if command -v zoxide >/dev/null 2>&1; then
  eval "$(zoxide init --cmd cd zsh)"
fi

# Enable fzf
if command -v fzf >/dev/null 2>&1; then
  eval "$(fzf --zsh)"
fi

# enable starship
if command -v starship >/dev/null 2>&1; then
  eval "$(starship init zsh)"
fi

# History configuration
HISTSIZE=10000
SAVEHIST=20000
HISTFILE="$HOME/.zsh_history"
setopt hist_ignore_all_dups
setopt hist_ignore_space
setopt append_history
setopt share_history

# lsd reads ls flags, so ls stays ls with nicer output.
#
# grep has no alias at all. It used to be aliased to rg, which is not a drop in
# for it and does not claim to be. Its -r is --replace, not --recursive, so
#
#   grep -r hello .
#
# searched for the regex . and replaced every character it matched, printing
# hellohellohellohello... and exiting 0. rg also skips anything .gitignore
# excludes and every hidden file, so a plain grep inside a repository quietly
# missed files grep would have found. Both failures look like results.
#
# grep is grep and rg is rg. Both are installed, and each keeps the flags its
# own documentation describes.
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
