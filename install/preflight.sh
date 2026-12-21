#!/bin/bash
# Preflight checks. Sourced only.

preflight() {
  if [[ ! -f /etc/arch-release ]]; then
    echo -e "${RED}This script is designed for Arch Linux only!${NC}"
    exit 1
  fi

  local AUR_DETECT="${DOTFILES_DIR}/.local/bin/hyprsimple-aur-helper.sh"
  if [[ ! -r $AUR_DETECT ]]; then
    echo -e "${RED}Missing $AUR_DETECT, so this clone is incomplete.${NC}"
    exit 1
  fi
  # shellcheck source=/dev/null
  source "$AUR_DETECT"

  local aur_status=0
  AUR_HELPER="$(aur_helper)" || aur_status=$?

  if ((aur_status == 2)); then
    echo -e "${RED}Install an AUR helper, or unset HYPRSIMPLE_AUR_HELPER.${NC}"
    exit 1
  elif ((aur_status != 0)); then
    local AUR_BUILD="paru"
    if [[ -t 0 ]] && ((!UNATTENDED)); then
      read -rp "No AUR helper found. Install which one? [paru/yay] (paru) " reply
      case "${reply,,}" in
        yay) AUR_BUILD="yay" ;;
        *) AUR_BUILD="paru" ;;
      esac
    else
      echo -e "${YELLOW}No AUR helper found. Installing paru.${NC}"
    fi
    echo -e "${YELLOW}Installing $AUR_BUILD...${NC}"
    if pacman -Si "$AUR_BUILD" &>/dev/null; then
      sudo pacman -S --needed "${CONFIRM[@]}" "$AUR_BUILD"
    else
      sudo pacman -Syu "${CONFIRM[@]}"
      sudo pacman -S --needed "${CONFIRM[@]}" git base-devel
      local AUR_BUILD_DIR
      AUR_BUILD_DIR="$(mktemp -d)"
      git clone --depth 1 "https://aur.archlinux.org/$AUR_BUILD.git" "$AUR_BUILD_DIR/$AUR_BUILD"
      (cd "$AUR_BUILD_DIR/$AUR_BUILD" && makepkg -si "${CONFIRM[@]}")
      rm -rf "$AUR_BUILD_DIR"
    fi
    AUR_HELPER="$AUR_BUILD"
  fi

  AUR_CONFIRM=()
  if ((UNATTENDED)); then
    mapfile -t AUR_CONFIRM < <(aur_unattended_flags "$AUR_HELPER")
  fi

  echo -e "${GREEN}Using AUR helper: $AUR_HELPER${NC}"
  echo ""
}
