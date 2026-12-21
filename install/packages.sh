#!/bin/bash
# Package installation. Sourced only.

install_packages() {
  local installer=() saw_separator=0
  while (( $# > 0 )); do
    if [[ $1 == "--" ]]; then
      saw_separator=1
      shift
      break
    fi
    installer+=("$1")
    shift
  done

  if (( ! saw_separator )); then
    echo -e "${RED}install_packages was called without a -- separator${NC}" >&2
    exit 1
  fi

  local packages=("$@")
  (( ${#packages[@]} == 0 )) && return 0

  if "${installer[@]}" --needed "${packages[@]}"; then
    return 0
  fi

  echo -e "${YELLOW}Bulk install failed. Retrying individually...${NC}"
  local pkg
  for pkg in "${packages[@]}"; do
    if ((UNATTENDED)); then
      if ! "${installer[@]}" --needed "$pkg" >/dev/null 2>&1; then
        echo -e "${RED}Could not install: $pkg${NC}"
        FAILED_PACKAGES+=("$pkg")
      fi
    else
      if ! "${installer[@]}" --needed "$pkg"; then
        echo -e "${RED}Could not install: $pkg${NC}"
        FAILED_PACKAGES+=("$pkg")
      fi
    fi
  done
}

install_package_list() {
  local list_file="$1"
  shift
  local packages=()
  mapfile -t packages < <(grep -v '^\s*#' "$list_file" | grep -v '^\s*$')
  (( ${#packages[@]} == 0 )) && return 0
  install_packages "$@" -- "${packages[@]}"
}

install_default_packages() {
  echo -e "${YELLOW}Installing official packages...${NC}"
  if [[ -f "$DOTFILES_DIR/packages.txt" ]]; then
    sudo pacman -Syu "${CONFIRM[@]}"
    install_package_list "$DOTFILES_DIR/packages.txt" sudo pacman -S "${CONFIRM[@]}"
  else
    echo -e "${RED}packages.txt not found!${NC}"
    exit 1
  fi

  echo -e "${YELLOW}Installing AUR packages...${NC}"
  if [[ -f "$DOTFILES_DIR/aur-packages.txt" ]]; then
    "$AUR_HELPER" -Syu "${AUR_CONFIRM[@]}" || echo -e "${YELLOW}AUR sync reported warnings; continuing with package list.${NC}"
    install_package_list "$DOTFILES_DIR/aur-packages.txt" "$AUR_HELPER" -S "${AUR_CONFIRM[@]}"
  else
    echo -e "${YELLOW}aur-packages.txt not found, skipping AUR packages${NC}"
  fi
}
