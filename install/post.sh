#!/bin/bash
# Final steps including Fajr assets (Fluent icons, Bibata-Modern-Ice cursor)
# and post-install (Fileman, recommended extras).
# Sourced by install.sh — single unified installer flow.

load_fajr_extras_libs() {
  local extras_root="$DOTFILES_DIR/extras"
  if [[ ! -f "$extras_root/lib/installer.sh" || ! -f "$extras_root/lib/package-manager.sh" || ! -f "$extras_root/lib/catalog.sh" ]]; then
    echo -e "${YELLOW}Fajr extras libraries not found under $extras_root; skipping.${NC}"
    return 1
  fi
  # shellcheck source=../extras/lib/installer.sh
  source "$extras_root/lib/installer.sh"
  # shellcheck source=../extras/lib/package-manager.sh
  source "$extras_root/lib/package-manager.sh"
  # shellcheck source=../extras/lib/catalog.sh
  source "$extras_root/lib/catalog.sh"
}

# Run before theme-switcher.sh so Fluent icons and Bibata-Modern-Ice cursor
# are already present in ~/.local/share/icons when the default theme is applied.
install_fajr_assets() {
  echo -e "${YELLOW}Installing Fajr icon & cursor themes...${NC}"
  load_fajr_extras_libs || return 0

  echo "Installing Fluent icon theme..."
  install_fluent_icons || echo -e "${YELLOW}Fluent icon theme install failed.${NC}"

  echo ""
  echo "Installing Bibata-Modern-Ice cursor theme..."
  install_bibata_cursor || echo -e "${YELLOW}Bibata-Modern-Ice cursor theme install failed.${NC}"
  echo ""
}

run_fajr_post_steps() {
  load_fajr_extras_libs || return 0

  echo "Installing Fileman..."
  install_fileman || echo -e "${YELLOW}Fileman install failed or was skipped.${NC}"

  echo ""
  echo "Recommended extras (you can skip all of them):"
  echo "  - btop (system monitor)"
  echo "  - nwg-look (GTK theme tool)"
  echo "  - HyprMod (external Hyprland settings app)"
  echo ""

  local ans="n"
  if [[ -t 0 ]]; then
    read -rp "Install recommended extras now? [y/N] " ans || ans=""
  else
    echo "Non-interactive session detected; skipping optional recommended extras."
  fi

  if [[ $ans == [yY] ]]; then
    local pkg
    for pkg in btop nwg-look; do
      if is_installed "$pkg"; then
        echo "Already installed: $pkg"
      else
        install_pkg "$pkg" || echo -e "${YELLOW}Failed to install $pkg${NC}"
      fi
    done
    echo ""
    install_hyprmod || echo -e "${YELLOW}HyprMod install failed or was skipped.${NC}"
  else
    echo "Skipped. You can install them later with: fajr-extras install <package>"
  fi
}

run_post_install() {
  echo ""
  echo -e "${YELLOW}Running Fajr post-install steps...${NC}"
  run_fajr_post_steps

  if pgrep -x Hyprland >/dev/null 2>&1; then
    hyprctl reload >/dev/null 2>&1 || true
    hyprctl setcursor Bibata-Modern-Ice 24 >/dev/null 2>&1 || true
    if [[ -f "$HOME/.local/bin/hyprsimple-restart-bar.sh" ]]; then
      echo -e "${YELLOW}Starting the bar...${NC}"
      bash "$HOME/.local/bin/hyprsimple-restart-bar.sh" || true
    fi
  fi

  echo ""
  if (( ${#FAILED_PACKAGES[@]} > 0 )); then
    echo -e "${RED}======================================"
    echo "  Installed, but some packages failed"
    echo -e "======================================${NC}"
    printf '  %s\n' "${FAILED_PACKAGES[@]}"
    echo ""
  else
    echo -e "${GREEN}======================================"
    echo "  Installation Complete!"
    echo -e "======================================${NC}"
  fi

  echo ""
  echo "Configuration files have been copied."
  echo "Log saved to $INSTALL_LOG"
  echo ""
  echo "Next steps:"
  echo "1. Log out and log back in to Hyprland"
  echo "2. Customize ~/.config/hypr/monitors.lua if needed"
  echo "3. Update later with: fajr-update"
  echo ""
}
