#!/bin/bash
# Package manager helpers (pacman + AUR)

# shellcheck source=hyprsimple-aur-helper.sh
source "${HYPRSIMPLE_PATH:-$HOME/.local/share/hyprsimple}/.local/bin/hyprsimple-aur-helper.sh" 2>/dev/null || true

install_pkg() {
  local pkg="$1"
  if is_installed "$pkg"; then
    echo "Already installed: $pkg"
    return 0
  fi

  # Simple heuristic: if pacman -Si succeeds, it's official
  if pacman -Si "$pkg" >/dev/null 2>&1; then
    sudo pacman -S --needed --noconfirm "$pkg"
  else
    local helper
    helper=$(aur_helper 2>/dev/null) || {
      echo "No AUR helper found. Install paru or yay first." >&2
      return 1
    }
    "$helper" -S --needed --noconfirm "$pkg"
  fi
}

remove_pkg() {
  local pkg="$1"
  if ! is_installed "$pkg"; then
    echo "Not installed: $pkg"
    return 0
  fi
  sudo pacman -Rns --noconfirm "$pkg" || true
}
