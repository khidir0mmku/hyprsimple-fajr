#!/bin/bash
# Hyprsimple Fajr installer — thin orchestrator.
# Behavior-preserving refactor. Hardware logic lives in dedicated modules.

set -eEo pipefail

DOTFILES_DIR="$(pwd)"
export HYPRSIMPLE_PATH="${HYPRSIMPLE_PATH:-$HOME/.local/share/hyprsimple}"

UNATTENDED=1
SESSION_ENTRY=0
for arg in "$@"; do
  case "$arg" in
    --interactive) UNATTENDED=0 ;;
    --session-entry) SESSION_ENTRY=1 ;;
    -h|--help)
      cat <<'USAGE'
Usage: ./install.sh [--interactive] [--session-entry]

  (no argument)    Install without stopping to confirm.
  --interactive    Confirm each package operation.
  --session-entry  Add a Hyprsimple entry to the login screen.
USAGE
      exit 0
      ;;
    *)
      echo "Unknown option: $arg"
      exit 1
      ;;
  esac
done

# shellcheck source=install/common.sh
source "$DOTFILES_DIR/install/common.sh"
setup_logging

echo "======================================"
echo "  Hyprsimple Fajr Installation"
echo "======================================"
echo ""

CONFIRM=()
if ((UNATTENDED)); then
  CONFIRM=(--noconfirm)
  echo -e "${YELLOW}Installing without confirmations. Pass --interactive to be asked.${NC}"
  echo ""
fi

setup_sudo_keepalive

# shellcheck source=install/preflight.sh
source "$DOTFILES_DIR/install/preflight.sh"
preflight

# shellcheck source=install/packages.sh
source "$DOTFILES_DIR/install/packages.sh"
install_default_packages

# shellcheck source=install/nvidia.sh
source "$DOTFILES_DIR/install/nvidia.sh"
run_nvidia_setup

# shellcheck source=install/intel.sh
source "$DOTFILES_DIR/install/intel.sh"
run_intel_setup

# shellcheck source=install/vulkan.sh
source "$DOTFILES_DIR/install/vulkan.sh"
run_vulkan_setup

# shellcheck source=install/system.sh
source "$DOTFILES_DIR/install/system.sh"
setup_services

# shellcheck source=install/config.sh
source "$DOTFILES_DIR/install/config.sh"
install_full_config

if [[ -x "$HOME/.local/bin/theme-switcher.sh" ]]; then
  DEFAULT_THEME="hyprsimple"
  echo -e "${YELLOW}Initializing Theme Manager (Default: ${DEFAULT_THEME})...${NC}"
  ln -sfn "$HYPRSIMPLE_PATH/default/hypr" "$HOME/.config/hypr/hyprsimple" || true
  THEME_SWITCHER_NO_RELOAD=1 bash "$HOME/.local/bin/theme-switcher.sh" "$DEFAULT_THEME" || true
  echo -e "${GREEN}Theme initialized${NC}"
fi

if [[ -x "$HOME/.local/bin/terminal.sh" ]]; then
  echo -e "${YELLOW}Configuring shell integration...${NC}"
  bash "$HOME/.local/bin/terminal.sh" || true
fi

# shellcheck source=install/post.sh
source "$DOTFILES_DIR/install/post.sh"
run_post_install

if ((SESSION_ENTRY)); then
  echo -e "${YELLOW}Adding the Hyprsimple login entry...${NC}"
  "$HOME/.local/bin/hyprsimple-session.sh" || echo -e "${YELLOW}Login entry not added. Run hyprsimple-session.sh later.${NC}"
fi

echo "Done."
