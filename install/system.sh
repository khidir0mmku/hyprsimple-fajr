#!/bin/bash
# System and user service setup. Sourced only.

setup_services() {
  echo -e "${YELLOW}Setting up system services...${NC}"
  if command -v bluetoothctl &>/dev/null; then
    sudo systemctl enable bluetooth.service || true
  fi
  sudo systemctl disable systemd-networkd-wait-online.service 2>/dev/null || true
  echo -e "${GREEN}System service setup complete${NC}"
  echo ""
}

setup_user_services() {
  echo -e "${YELLOW}Enabling user services for Hyprland...${NC}"

  mkdir -p "$HOME/Videos" "$HOME/Pictures"

  systemctl --user enable --now pipewire pipewire-pulse wireplumber 2>/dev/null || true

  if [[ -f "$HOME/.config/systemd/user/battery-monitor.timer" ]]; then
    systemctl --user daemon-reload 2>/dev/null || true
    systemctl --user enable battery-monitor.timer 2>/dev/null || true
    echo -e "${GREEN}Battery monitor enabled${NC}"
  fi

  if [[ -f "$HOME/.config/systemd/user/hyprsimple-audio-autoswitch.service" ]]; then
    systemctl --user daemon-reload 2>/dev/null || true
    systemctl --user enable hyprsimple-audio-autoswitch.service 2>/dev/null || true
    echo -e "${GREEN}Bluetooth audio auto-switching enabled${NC}"
  fi

  if [[ -f /usr/lib/systemd/user/hyprsunset.service ]]; then
    mkdir -p "$HOME/.config/systemd/user/hyprsunset.service.d"
    ln -sfn "$HYPRSIMPLE_PATH/default/systemd/hyprsunset-restart.conf" \
      "$HOME/.config/systemd/user/hyprsunset.service.d/10-hyprsimple.conf"
    systemctl --user daemon-reload 2>/dev/null || true
    systemctl --user enable hyprsunset.service 2>/dev/null || true
    echo -e "${GREEN}hyprsunset enabled${NC}"
  fi

  systemctl --user enable --now hyprpaper.service 2>/dev/null || true
  systemctl --user enable --now hyprpolkitagent.service 2>/dev/null || true

  echo -e "${GREEN}User service setup complete${NC}"
  echo ""
}
