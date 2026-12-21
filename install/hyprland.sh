#!/bin/bash
# Hyprland config installation. Sourced only.

install_hyprland_config() {
  echo -e "${YELLOW}Installing hyprsimple to $HYPRSIMPLE_PATH...${NC}"
  mkdir -p "$HYPRSIMPLE_PATH"
  rsync -a --exclude='.git' --exclude='install' "$DOTFILES_DIR/" "$HYPRSIMPLE_PATH/" || true
  echo ""
}
