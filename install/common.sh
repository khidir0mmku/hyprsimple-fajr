#!/bin/bash
# Shared helpers for the Hyprsimple Fajr installer.
# Sourced by install.sh — do not execute directly.

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

INSTALL_LOG="${INSTALL_LOG:-$HOME/.local/state/hyprsimple/install.log}"
FAILED_PACKAGES=()
FAILED_PLUGINS=()

debug_command() {
  if [[ -x "$HOME/.local/bin/hyprsimple-debug.sh" ]]; then
    echo "$HOME/.local/bin/hyprsimple-debug.sh"
  else
    echo "${DOTFILES_DIR:-.}/.local/bin/hyprsimple-debug.sh"
  fi
}

on_error() {
  local exit_code=$?
  local line=$1
  local failed_command=$BASH_COMMAND
  echo ""
  echo -e "${RED}======================================"
  echo "  Installation failed"
  echo -e "======================================${NC}"
  echo ""
  echo -e "${RED}install.sh line $line exited with status $exit_code:${NC}"
  echo "  $failed_command"
  echo ""
  echo "Full log: $INSTALL_LOG"
  echo ""
  echo "To report this, run:"
  echo ""
  echo "  $(debug_command)"
  echo ""
}

setup_logging() {
  mkdir -p "$(dirname "$INSTALL_LOG")"
  : >"$INSTALL_LOG"
  exec > >(tee -a "$INSTALL_LOG") 2>&1
  trap 'on_error $LINENO' ERR
}

setup_sudo_keepalive() {
  SUDO_KEEPALIVE_PID=""
  stop_sudo_keepalive() {
    [[ -n $SUDO_KEEPALIVE_PID ]] || return 0
    kill "$SUDO_KEEPALIVE_PID" 2>/dev/null || true
    SUDO_KEEPALIVE_PID=""
  }
  trap stop_sudo_keepalive EXIT

  if ! sudo -n true 2>/dev/null; then
    echo -e "${YELLOW}This install needs sudo. You will be asked once, now.${NC}"
    if ! sudo -v; then
      echo -e "${RED}Could not authenticate with sudo, so nothing was installed.${NC}"
      exit 1
    fi
  fi

  while true; do
    sleep 60
    kill -0 "$$" 2>/dev/null || exit
    sudo -n true 2>/dev/null || exit
  done &
  SUDO_KEEPALIVE_PID=$!
}
