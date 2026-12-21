#!/bin/bash
# Intel GPU video decode setup. Sourced only.

detect_and_install_intel_video() {
  echo -e "${YELLOW}Detecting an Intel GPU for video decoding...${NC}"

  if ! lspci | grep -iE "(VGA|Display).*Intel" >/dev/null 2>&1; then
    echo -e "${GREEN}No Intel GPU detected, skipping${NC}"
    return 0
  fi

  install_packages sudo pacman -S --needed --noconfirm -- intel-media-driver || true

  if pacman -Qq intel-media-driver &>/dev/null; then
    echo -e "${GREEN}Intel video decode driver installed, so video is decoded on the GPU${NC}"
  else
    echo -e "${YELLOW}The Intel video decode driver did not install, so video will be decoded on the CPU.${NC}"
  fi
}

run_intel_setup() {
  detect_and_install_intel_video || true
}
