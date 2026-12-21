echo "Install Bibata-Modern-Ice Hyprcursor assets and enforce Bibata default cursor"

HYPRSIMPLE_PATH="${HYPRSIMPLE_PATH:-$HOME/.local/share/hyprsimple}"
CURSOR_NAME="Bibata-Modern-Ice"
CURSOR_SIZE="24"

xcursor_installed() {
  local dir
  for dir in "$HOME/.local/share/icons" "$HOME/.icons" /usr/share/icons; do
    [[ -d $dir/$CURSOR_NAME/cursors ]] && return 0
  done
  return 1
}

hyprcursor_installed() {
  local dir
  for dir in "$HOME/.local/share/icons" "$HOME/.icons" /usr/share/icons; do
    [[ -f $dir/$CURSOR_NAME/manifest.hl && -d $dir/$CURSOR_NAME/hyprcursors ]] && return 0
  done
  return 1
}

uwsm_env_ready() {
  local env_file="$HOME/.config/uwsm/env"
  [[ -f $env_file ]] || return 0
  grep -qx "export XCURSOR_THEME=$CURSOR_NAME" "$env_file" &&
    grep -qx "export HYPRCURSOR_THEME=$CURSOR_NAME" "$env_file"
}

if xcursor_installed &&
  hyprcursor_installed &&
  [[ -f "$HOME/.icons/default/index.theme" ]] &&
  grep -qx "Inherits=$CURSOR_NAME" "$HOME/.icons/default/index.theme" &&
  [[ -f "$HOME/.local/share/icons/default/index.theme" ]] &&
  grep -qx "Inherits=$CURSOR_NAME" "$HOME/.local/share/icons/default/index.theme" &&
  uwsm_env_ready; then
  exit 0
fi

if ! xcursor_installed || ! hyprcursor_installed; then
  if [[ -r "$HYPRSIMPLE_PATH/extras/lib/installer.sh" ]]; then
    # shellcheck source=/dev/null
    source "$HYPRSIMPLE_PATH/extras/lib/installer.sh"
    if ! install_bibata_cursor; then
      echo "Could not install $CURSOR_NAME (XCursor + Hyprcursor) cursor theme." >&2
      exit 1
    fi
  else
    echo "Missing $HYPRSIMPLE_PATH/extras/lib/installer.sh; cannot install $CURSOR_NAME." >&2
    exit 1
  fi
fi

if ! xcursor_installed || ! hyprcursor_installed; then
  echo "$CURSOR_NAME (XCursor + Hyprcursor) is still incomplete after install." >&2
  exit 1
fi

if [[ -d "$HOME/.local/share/icons/$CURSOR_NAME" ]]; then
  mkdir -p "$HOME/.icons"
  [[ -e "$HOME/.icons/$CURSOR_NAME" || -L "$HOME/.icons/$CURSOR_NAME" ]] ||
    ln -sfn "$HOME/.local/share/icons/$CURSOR_NAME" "$HOME/.icons/$CURSOR_NAME"
fi

for icon_default_dir in "$HOME/.icons/default" "$HOME/.local/share/icons/default"; do
  mkdir -p "$icon_default_dir"
  printf '[Icon Theme]\nInherits=%s\n' "$CURSOR_NAME" >"$icon_default_dir/index.theme"
done

for theme_name in hyprsimple catppuccin rosepine; do
  if [[ -d "$HOME/.config/hypr/themes/$theme_name" ]]; then
    printf '%s\n' "$CURSOR_NAME" >"$HOME/.config/hypr/themes/$theme_name/cursor-theme"
  fi
done

set_env_var() {
  local file="$1" name="$2" value="$3"
  [[ -f $file ]] || return 0
  local tmp="$file.tmp.$$"
  grep -v "^export $name=" "$file" >"$tmp" || true
  printf 'export %s=%s\n' "$name" "$value" >>"$tmp"
  mv -f "$tmp" "$file"
}

set_env_var "$HOME/.config/uwsm/env" XCURSOR_THEME "$CURSOR_NAME"
set_env_var "$HOME/.config/uwsm/env" XCURSOR_SIZE "$CURSOR_SIZE"
set_env_var "$HOME/.config/uwsm/env" HYPRCURSOR_THEME "$CURSOR_NAME"
set_env_var "$HOME/.config/uwsm/env" HYPRCURSOR_SIZE "$CURSOR_SIZE"

set_gtk_key() {
  local file="$1" key="$2" val="$3"
  if [[ ! -f $file ]]; then
    printf '[Settings]\n%s=%s\n' "$key" "$val" >"$file"
    return 0
  fi
  local tmp="$file.hyprsimple.$$"
  awk -v key="$key" -v val="$val" '
    /^[[:space:]]*\[/ {
      if (in_settings && !done) { print key "=" val; done = 1 }
      in_settings = ($0 ~ /^[[:space:]]*\[Settings\][[:space:]]*$/)
      if (in_settings) seen_settings = 1
      print
      next
    }
    in_settings && $0 ~ ("^[[:space:]]*" key "[[:space:]]*=") {
      if (!done) { print key "=" val; done = 1 }
      next
    }
    { print }
    END {
      if (!done) {
        if (in_settings) print key "=" val
        else if (!seen_settings) { print ""; print "[Settings]"; print key "=" val }
      }
    }
  ' "$file" >"$tmp" || { rm -f "$tmp"; return 0; }
  if [[ -s $tmp ]]; then
    mv -f "$tmp" "$file"
  else
    rm -f "$tmp"
  fi
}

for gtk_dir in "$HOME/.config/gtk-3.0" "$HOME/.config/gtk-4.0"; do
  mkdir -p "$gtk_dir"
  set_gtk_key "$gtk_dir/settings.ini" "gtk-cursor-theme-name" "$CURSOR_NAME"
  set_gtk_key "$gtk_dir/settings.ini" "gtk-cursor-theme-size" "$CURSOR_SIZE"
done

if command -v gsettings >/dev/null 2>&1; then
  gsettings set org.gnome.desktop.interface cursor-theme "$CURSOR_NAME" 2>/dev/null || true
  gsettings set org.gnome.desktop.interface cursor-size "$CURSOR_SIZE" 2>/dev/null || true
fi

if command -v pgrep >/dev/null 2>&1 && pgrep -x Hyprland >/dev/null 2>&1 &&
  command -v hyprctl >/dev/null 2>&1; then
  hyprctl setcursor "$CURSOR_NAME" "$CURSOR_SIZE" >/dev/null 2>&1 || true
fi

exit 0
