#!/bin/bash
# NVIDIA driver detection and installation.
# Full original logic extracted from install.sh (behavior-preserving).

detect_and_install_nvidia() {
  echo -e "${YELLOW}Detecting NVIDIA GPU...${NC}"

  if ! bash "$DOTFILES_DIR/.local/bin/hw-nvidia.sh"; then
    echo -e "${GREEN}No NVIDIA GPU detected, skipping${NC}"
    return 0
  fi
  NVIDIA="$(lspci | grep -i 'nvidia' || true)"

  echo -e "${GREEN}NVIDIA GPU detected: $NVIDIA${NC}"

  MODULES_DIR="${HYPRSIMPLE_MODULES_DIR:-/usr/lib/modules}"
  KERNEL_BASE="$(cat "$MODULES_DIR/$(uname -r)/pkgbase" 2>/dev/null || true)"
  if [[ -z $KERNEL_BASE ]]; then
    echo -e "${YELLOW}Could not detect kernel package base; skipping NVIDIA driver install. Install '<kernel>-headers' and an NVIDIA driver manually: https://wiki.archlinux.org/title/NVIDIA${NC}"
    return 0
  fi
  KERNEL_HEADERS="${KERNEL_BASE}-headers"

  NVIDIA_OPEN_PREBUILT=""
  if pacman -Si "${KERNEL_BASE}-nvidia-open" &>/dev/null; then
    NVIDIA_OPEN_PREBUILT="${KERNEL_BASE}-nvidia-open"
  fi

  if echo "$NVIDIA" | grep -qE "GTX 16[0-9]{2}|RTX [2-5][0-9]{3}|RTX PRO [0-9]{4}|Quadro RTX|RTX A[0-9]{4}|A[1-9][0-9]{2}|H[1-9][0-9]{2}|T4|L[0-9]+"; then
    if [[ -n $NVIDIA_OPEN_PREBUILT ]]; then
      NVIDIA_DRIVER_PACKAGES=("$NVIDIA_OPEN_PREBUILT" nvidia-utils)
    else
      NVIDIA_DRIVER_PACKAGES=("$KERNEL_HEADERS" nvidia-open-dkms nvidia-utils)
    fi
    NVIDIA_EXTRA_PACKAGES=(libva-nvidia-driver nvidia-prime)
    NVIDIA_LIB32_PACKAGES=(lib32-nvidia-utils)
    NVIDIA_INSTALLER=(sudo pacman -S "${CONFIRM[@]}")
    GPU_ARCH="turing_plus"
  elif echo "$NVIDIA" | grep -qE "GTX (9[0-9]{2}|10[0-9]{2})|GT 10[0-9]{2}|Quadro [PM][0-9]{3,4}|Quadro GV100|MX *[0-9]+|Titan (X|Xp|V)|Tesla V100"; then
    NVIDIA_DRIVER_PACKAGES=("$KERNEL_HEADERS" nvidia-580xx-dkms nvidia-580xx-utils)
    NVIDIA_EXTRA_PACKAGES=(nvidia-prime)
    NVIDIA_LIB32_PACKAGES=(lib32-nvidia-580xx-utils)
    NVIDIA_INSTALLER=("$AUR_HELPER" -S "${AUR_CONFIRM[@]}")
    GPU_ARCH="maxwell_pascal_volta"
  else
    echo -e "${YELLOW}No compatible NVIDIA driver found. See: https://wiki.archlinux.org/title/NVIDIA${NC}"
    return 0
  fi

  NVIDIA_PACKAGES=("${NVIDIA_EXTRA_PACKAGES[@]}")
  INSTALLED_MODULE="$(pacman -Qq NVIDIA-MODULE 2>/dev/null | head -1 || true)"
  if [[ -n $INSTALLED_MODULE ]]; then
    echo -e "${GREEN}$INSTALLED_MODULE already provides the NVIDIA kernel module, so the driver stack is being left as it is. Installing only ${NVIDIA_EXTRA_PACKAGES[*]}.${NC}"
  else
    NVIDIA_PACKAGES=("${NVIDIA_DRIVER_PACKAGES[@]}" "${NVIDIA_PACKAGES[@]}")
    if pacman-conf --repo-list 2>/dev/null | grep -qx multilib; then
      NVIDIA_PACKAGES+=("${NVIDIA_LIB32_PACKAGES[@]}")
    else
      echo -e "${YELLOW}[multilib] is not enabled, so 32-bit NVIDIA packages are skipped.${NC}"
    fi
  fi

  install_packages "${NVIDIA_INSTALLER[@]}" -- "${NVIDIA_PACKAGES[@]}"

  # Environment block for NVIDIA
  set_env_block "$HOME/.config/uwsm/env" nvidia \
    "export __GLX_VENDOR_LIBRARY_NAME=nvidia" \
    "export GBM_BACKEND=nvidia-drm" \
    "export __GL_GSYNC_ALLOWED=1" \
    "export __GL_VRR_ALLOWED=1"

  sudo mkinitcpio -P || echo -e "${YELLOW}mkinitcpio -P reported warnings; verify your initramfs before rebooting.${NC}"

  echo -e "${GREEN}NVIDIA setup complete (arch: $GPU_ARCH)${NC}"
}

run_nvidia_setup() {
  detect_and_install_nvidia
}
