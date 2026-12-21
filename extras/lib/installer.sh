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
  local theme_dir="$dest/Bibata-Modern-Ice"
  local need_xcursor=0
  local need_hyprcursor=0

  [[ -d "$theme_dir/cursors" ]] || need_xcursor=1
  [[ -f "$theme_dir/manifest.hl" && -d "$theme_dir/hyprcursors" ]] || need_hyprcursor=1

  mkdir -p "$dest" "$legacy_dest"

  if (( !need_xcursor && !need_hyprcursor )); then
    [[ -e "$legacy_dest/Bibata-Modern-Ice" || -L "$legacy_dest/Bibata-Modern-Ice" ]] || \
      ln -sfn "$theme_dir" "$legacy_dest/Bibata-Modern-Ice"
    echo "Bibata-Modern-Ice cursor theme (XCursor + Hyprcursor) is already installed."
    return 0
  fi

  local tmp
  tmp=$(mktemp -d)

  if (( need_xcursor )); then
    if ! curl -fsSL "https://github.com/ful1e5/Bibata_Cursor/releases/latest/download/Bibata-Modern-Ice.tar.xz" -o "$tmp/Bibata-Modern-Ice.tar.xz" ||
       ! tar -xJf "$tmp/Bibata-Modern-Ice.tar.xz" -C "$dest"; then
      rm -rf "$tmp"
      return 1
    fi
  fi

  if (( need_hyprcursor )); then
    mkdir -p "$theme_dir"
    if ! curl -fsSL "https://github.com/LOSEARDES77/Bibata-Cursor-hyprcursor/releases/latest/download/hypr_Bibata-Modern-Ice.tar.gz" -o "$tmp/hypr_Bibata-Modern-Ice.tar.gz" ||
       ! tar -xzf "$tmp/hypr_Bibata-Modern-Ice.tar.gz" -C "$theme_dir"; then
      rm -rf "$tmp"
      return 1
    fi
  fi

  rm -rf "$tmp"
  [[ -e "$legacy_dest/Bibata-Modern-Ice" || -L "$legacy_dest/Bibata-Modern-Ice" ]] || \
    ln -sfn "$theme_dir" "$legacy_dest/Bibata-Modern-Ice"
  echo "Bibata-Modern-Ice cursor theme (XCursor + Hyprcursor) installed."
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
