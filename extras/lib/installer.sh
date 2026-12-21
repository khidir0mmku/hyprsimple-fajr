#!/bin/bash
# Special installers that are not plain packages

install_fileman() {
  echo "Installing Fileman (clean, with portal)..."
  curl -fsSL https://raw.githubusercontent.com/0znio/fileman/main/install.sh | sh -s -- --no-deps --portal
}

install_fluent_icons() {
  if [[ -d "$HOME/.local/share/icons/Fluent" || -d "$HOME/.local/share/icons/Fluent-dark" ]]; then
    echo "Fluent icon theme is already installed."
    return 0
  fi
  local tmp
  tmp=$(mktemp -d)
  git clone --depth=1 https://github.com/vinceliuice/Fluent-icon-theme.git "$tmp/Fluent-icon-theme"
  (cd "$tmp/Fluent-icon-theme" && bash ./install.sh)
  rm -rf "$tmp"
  echo "Fluent icon theme installed (standard variant)."
}

install_bibata_cursor() {
  local dest="$HOME/.local/share/icons"
  local legacy_dest="$HOME/.icons"
  if [[ -d "$dest/Bibata-Modern-Ice/cursors" ]]; then
    mkdir -p "$legacy_dest"
    [[ -e "$legacy_dest/Bibata-Modern-Ice" || -L "$legacy_dest/Bibata-Modern-Ice" ]] || \
      ln -sfn "$dest/Bibata-Modern-Ice" "$legacy_dest/Bibata-Modern-Ice"
    echo "Bibata-Modern-Ice cursor theme is already installed."
    return 0
  fi
  mkdir -p "$dest" "$legacy_dest"
  local tmp
  tmp=$(mktemp -d)
  if ! curl -fsSL "https://github.com/ful1e5/Bibata_Cursor/releases/latest/download/Bibata-Modern-Ice.tar.xz" -o "$tmp/Bibata-Modern-Ice.tar.xz" ||
     ! tar -xJf "$tmp/Bibata-Modern-Ice.tar.xz" -C "$dest"; then
    rm -rf "$tmp"
    return 1
  fi
  rm -rf "$tmp"
  [[ -e "$legacy_dest/Bibata-Modern-Ice" || -L "$legacy_dest/Bibata-Modern-Ice" ]] || \
    ln -sfn "$dest/Bibata-Modern-Ice" "$legacy_dest/Bibata-Modern-Ice"
  echo "Bibata-Modern-Ice cursor theme installed."
}

install_hyprmod() {
  cat <<'EOF'
HyprMod is a third-party installer from:
  https://github.com/BlueManCZ/hyprmod
  https://raw.githubusercontent.com/BlueManCZ/hyprmod/main/install.sh

It is not part of Hyprsimple Fajr. Review the script before continuing.
EOF
  local ans="n"
  if [[ -t 0 ]]; then
    read -rp "Run the external HyprMod installer? [y/N] " ans || ans=""
  else
    echo "Non-interactive session detected; skipping third-party HyprMod installer."
  fi
  if [[ $ans == [yY] ]]; then
    curl -fsSL https://raw.githubusercontent.com/BlueManCZ/hyprmod/main/install.sh | sh
  else
    echo "Skipped."
  fi
}
