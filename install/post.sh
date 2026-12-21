#!/bin/bash
# Final steps including Fajr post-install. Sourced only.

run_post_install() {
  echo ""
  echo -e "${YELLOW}Running Fajr post-install steps...${NC}"
  if [[ -x "$DOTFILES_DIR/bin/fajr-post-install" ]]; then
    "$DOTFILES_DIR/bin/fajr-post-install" || echo -e "${YELLOW}Post-install finished with warnings.${NC}"
  else
    echo -e "${YELLOW}fajr-post-install not found. Run it manually later.${NC}"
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
