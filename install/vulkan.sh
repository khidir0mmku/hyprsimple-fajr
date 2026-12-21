#!/bin/bash
# Vulkan driver detection and installation. Sourced only.
# Full original logic extracted from install.sh (behavior-preserving).

detect_and_install_vulkan() {
  echo -e "${YELLOW}Detecting Vulkan-compatible GPUs...${NC}"

  declare -A VULKAN_DRIVERS=(
    [Intel]=vulkan-intel
    [AMD]=vulkan-radeon
    [Apple]=vulkan-asahi
  )

  VULKAN_PACKAGES=()
  for vendor in "${!VULKAN_DRIVERS[@]}"; do
    if lspci | grep -iE "(VGA|Display).*$vendor" >/dev/null 2>&1; then
      echo -e "${GREEN}Detected $vendor GPU, adding ${VULKAN_DRIVERS[$vendor]}${NC}"
      VULKAN_PACKAGES+=("${VULKAN_DRIVERS[$vendor]}")
    fi
  done

  if (( ${#VULKAN_PACKAGES[@]} > 0 )); then
    install_packages sudo pacman -S --noconfirm -- "${VULKAN_PACKAGES[@]}"
    echo -e "${GREEN}Vulkan drivers installed${NC}"
  else
    echo -e "${YELLOW}No Vulkan-compatible GPU detected${NC}"
  fi
}

run_vulkan_setup() {
  detect_and_install_vulkan || true
}
