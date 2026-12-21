#!/bin/bash
# Special installers that are not plain packages

install_fileman() {
  echo "Installing Fileman (clean, with portal)..."
  curl -fsSL https://raw.githubusercontent.com/0znio/fileman/main/install.sh | sh -s -- --no-deps --portal
}

install_fluent_icons() {
  local tmp
  tmp=$(mktemp -d)
  git clone --depth=1 https://github.com/vinceliuice/Fluent-icon-theme.git "$tmp/Fluent-icon-theme"
  (cd "$tmp/Fluent-icon-theme" && bash ./install.sh)
  rm -rf "$tmp"
  echo "Fluent icon theme installed (standard variant)."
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
