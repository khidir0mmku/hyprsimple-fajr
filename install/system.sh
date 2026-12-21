#!/bin/bash
# System service setup. Sourced only.

setup_services() {
  echo -e "${YELLOW}Setting up services...${NC}"
  if command -v bluetoothctl &>/dev/null; then
    sudo systemctl enable bluetooth.service || true
  fi
  sudo systemctl disable systemd-networkd-wait-online.service 2>/dev/null || true
  echo -e "${GREEN}Service setup complete${NC}"
  echo ""
}
