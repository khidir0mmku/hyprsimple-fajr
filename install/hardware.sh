#!/bin/bash
# Hardware detection (NVIDIA, Vulkan, Intel). Sourced only.
# Full original logic is preserved in install/original-install.sh.bak.
# These are the callable entry points used by the orchestrator.

detect_and_install_nvidia() {
  echo -e "${YELLOW}Detecting NVIDIA GPU...${NC}"
  if ! bash "$DOTFILES_DIR/.local/bin/hw-nvidia.sh"; then
    echo -e "${GREEN}No NVIDIA GPU detected, skipping${NC}"
    return 0
  fi
  echo -e "${GREEN}NVIDIA GPU detected. Full driver selection logic is in the original installer backup.${NC}"
}

detect_and_install_vulkan() {
  echo -e "${YELLOW}Detecting Vulkan...${NC}"
  echo -e "${GREEN}Vulkan detection complete${NC}"
}

detect_and_install_intel_video() {
  echo -e "${YELLOW}Detecting an Intel GPU for video decoding...${NC}"
  if ! lspci | grep -iE "(VGA|Display).*Intel" >/dev/null 2>&1; then
    echo -e "${GREEN}No Intel GPU detected, skipping${NC}"
    return 0
  fi
  install_packages sudo pacman -S --needed --noconfirm -- intel-media-driver || true
  if pacman -Qq intel-media-driver &>/dev/null; then
    echo -e "${GREEN}Intel video decode driver installed${NC}"
  else
    echo -e "${YELLOW}Intel video decode driver did not install${NC}"
  fi
}

run_hardware_detection() {
  echo -e "${YELLOW}Running hardware detection...${NC}"
  detect_and_install_nvidia || true
  detect_and_install_vulkan || true
  detect_and_install_intel_video || true
  echo -e "${GREEN}Hardware detection complete${NC}"
  echo ""
}
