#!/bin/bash
# Intel GPU video decode setup. Sourced only.

detect_and_install_intel_video() {
  echo -e "${YELLOW}Detecting an Intel GPU for video decoding...${NC}"

  if ! command -v lspci &>/dev/null; then
    echo -e "${YELLOW}lspci not found; skipping Intel GPU video decode detection.${NC}"
    return 0
  fi

  local gpu_lines
  gpu_lines="$(lspci 2>/dev/null || true)"

  if ! printf '%s\n' "$gpu_lines" | grep -iE "(VGA|Display).*Intel" >/dev/null 2>&1; then
    echo -e "${GREEN}No Intel GPU detected, skipping${NC}"
    return 0
  fi

  install_packages sudo pacman -S "${CONFIRM[@]}" -- intel-media-driver

  if pacman -Qq intel-media-driver &>/dev/null; then
    echo -e "${GREEN}Intel video decode driver installed, so video is decoded on the GPU${NC}"
  else
    echo -e "${YELLOW}The Intel video decode driver did not install, so video will be decoded on the CPU.${NC}"
  fi
}

run_intel_setup() {
  detect_and_install_intel_video
}
