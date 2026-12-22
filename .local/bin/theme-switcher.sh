#!/bin/bash

# Tested for before use, not sourced blind. A missing helper used to leave
# this script running with its functions undefined, delivering nothing and
# still reporting "Theme applied!" at the end.
# This one line cannot use require_helper, so it carries the check itself.
source "$HOME/.local/bin/hyprsimple-require.sh" 2>/dev/null || {
  echo "hyprsimple: missing helper: hyprsimple-require.sh. Run hyprsimple-update." >&2
  command -v notify-send >/dev/null &&
    notify-send -u critical "hyprsimple" "Missing helper: hyprsimple-require.sh. Run hyprsimple-update."
  exit 1
}
require_helper hypr-helpers.sh hyprsimple-theme-deliver.sh

# Usage: theme-switcher.sh [theme-name]
#   No argument: open the bar's theme picker, which runs this again with the
#                theme that was picked
#   With argument: apply that theme

THEMES_DIR="${THEMES_DIR:-$HOME/.config/hypr/themes}"
USER_THEMES_DIR="${USER_THEMES_DIR:-$HOME/.config/hypr/user/themes}"
CACHE_DIR="$HOME/.cache"
mkdir -p "$CACHE_DIR"

if [[ -n "$1" ]]; then
  THEME="$1"
else
  # The picker is a panel of the bar.
  exec qs -p "${HYPRSIMPLE_PATH:-$HOME/.local/share/hyprsimple}/default/quickshell" ipc call bar toggle themes
fi
[[ -z "$THEME" ]] && exit 0

if [[ -d "$USER_THEMES_DIR/$THEME" ]]; then
  THEME_PATH="$USER_THEMES_DIR/$THEME"
else
  THEME_PATH="$THEMES_DIR/$THEME"
fi

if [[ ! -d $THEME_PATH ]]; then
  echo "theme-switcher: theme '$THEME' not found" >&2
  exit 1
fi

# The bar freezes every screen before anything below changes it, and opens the
# new theme through a circle from the pointer once it is all in place. A bar
# that is not running, or does not answer, leaves the switch as it always was.
BAR="${HYPRSIMPLE_PATH:-$HOME/.local/share/hyprsimple}/default/quickshell"
bar_call() { timeout 2 qs -p "$BAR" ipc call bar "$@" 2>/dev/null; }
end_transition() { bar_call endThemeTransition >/dev/null; }
TRANSITION=0
if [[ -z "$THEME_SWITCHER_NO_RELOAD" && -d $THEME_PATH ]]; then
  read -r cursor_x cursor_y < <(hyprctl cursorpos 2>/dev/null | tr -d ',')
  if [[ $cursor_x =~ ^-?[0-9]+$ && $cursor_y =~ ^-?[0-9]+$ ]]; then
    bar_call beginThemeTransition "$cursor_x" "$cursor_y" >/dev/null && TRANSITION=1
  else
    bar_call beginThemeTransitionCentred >/dev/null && TRANSITION=1
  fi
  if ((TRANSITION)); then
    # Ended however this script stops, so a switch that fails part way does not
    # leave the old theme frozen on screen until the bar gives up on it.
    trap end_transition EXIT
    # Each call takes about 75 ms, so this waits a second at most.
    for _ in {1..12}; do
      [[ $(bar_call themeTransitionReady) == true ]] && break
    done
  fi
fi

# 1. Generate configs from templates (if colors.toml exists)
if [[ -f "$THEME_PATH/colors.toml" ]]; then
  "$HOME/.local/bin/theme-apply-templates.sh" "$THEME_PATH"
fi

# 2 to 8. Every generated file the theme ships, put where its program reads it.
#
# Shared with hyprsimple-update.sh, which re-renders the templates when one
# changes and has to deliver the result the same way. It used to carry its own
# shorter list and so delivered two of the eight.
deliver_theme_configs "$THEME_PATH"

# 9. Wallpaper (copy so hyprpaper detects change)
WALLPAPER=""
if [[ -d "$THEME_PATH/backgrounds" ]]; then
  # -L, so a wallpaper that is a symlink counts. Without it every theme whose
  # backgrounds hold a link had no wallpaper at all: find -type f does not match
  # a symlink, and the themes added with the colorscheme catalogue share one
  # image that way until they have their own.
  # jpg, jpeg, png and webp, matched without regard to case, and the same set in
  # every script that looks for a wallpaper. The switchers took *.png and *.jpg
  # only, so a .jpeg wallpaper appeared in the picker and then could not be set,
  # and a .webp one was invisible everywhere. hyprpaper links libwebp and reads
  # all four.
  WALLPAPER=$(find -L "$THEME_PATH/backgrounds" -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) | sort | head -1)
elif [[ -d "$THEME_PATH" ]]; then
  WALLPAPER=$(find -L "$THEME_PATH" -maxdepth 1 -type f \( -iname 'wallpaper.jpg' -o -iname 'wallpaper.jpeg' -o -iname 'wallpaper.png' -o -iname 'wallpaper.webp' \) | sort | head -1)
fi
if [[ -n "$WALLPAPER" ]]; then
  rm -f "$CACHE_DIR/current_wallpaper"
  cp "$WALLPAPER" "$CACHE_DIR/current_wallpaper"
  echo "$WALLPAPER" > "$CACHE_DIR/current_wallpaper_path"
fi

# Write hyprpaper.conf based on live wallpaper state. SHOW is what is on screen
# once this theme is applied: the folder when cycling, otherwise the image.
if [[ -f "$CACHE_DIR/live_wallpaper_enabled" && -d "$THEME_PATH/backgrounds" ]]; then
  write_hyprpaper_conf "$THEME_PATH/backgrounds" 30
  SHOW="$THEME_PATH/backgrounds"
else
  write_hyprpaper_conf "$HOME/.cache/current_wallpaper"
  SHOW="$WALLPAPER"
fi

# Lockscreen. The cache filename keeps its .png suffix because hyprlock.conf
# points at it by name. Hyprlock sniffs content, so a JPEG behind that name is
# fine, and the fallback below has always written one.
rm -f "$CACHE_DIR/current_lockscreen.png"
THEME_LOCKSCREEN=$(find "$THEME_PATH" -maxdepth 1 -type f -name 'lockscreen.*' | sort | head -1)
if [[ -n "$THEME_LOCKSCREEN" ]]; then
  cp "$THEME_LOCKSCREEN" "$CACHE_DIR/current_lockscreen.png"
elif [[ -n "$WALLPAPER" ]]; then
  cp "$WALLPAPER" "$CACHE_DIR/current_lockscreen.png"
fi

# 10. GTK/QT light/dark mode + Icon/Cursor settings
IS_LIGHT=0
if [[ -f "$THEME_PATH/light.mode" ]]; then
  IS_LIGHT=1
elif [[ -f "$THEME_PATH/palette.json" ]]; then
  surface_dim_hex=""
  if command -v jq >/dev/null 2>&1; then
    surface_dim_hex=$(jq -r '.surface_dim // empty' "$THEME_PATH/palette.json" 2>/dev/null || true)
  else
    surface_dim_hex=$(sed -n 's/.*"surface_dim"[[:space:]]*:[[:space:]]*"\(#[0-9A-Fa-f]\{6\}\)".*/\1/p' "$THEME_PATH/palette.json" | head -n 1)
  fi
  if [[ $surface_dim_hex =~ ^#[0-9A-Fa-f]{6}$ ]]; then
    IS_LIGHT=$(awk -v hex="$surface_dim_hex" '
      function hexval(s,   i, c, n, pos) {
        s = tolower(s); n = 0
        for (i = 1; i <= length(s); i++) {
          c = substr(s, i, 1)
          pos = index("0123456789abcdef", c)
          n = n * 16 + (pos - 1)
        }
        return n
      }
      function chan(h,   v) {
        v = hexval(h) / 255
        return (v <= 0.04045) ? v / 12.92 : ((v + 0.055) / 1.055) ^ 2.4
      }
      BEGIN {
        lum = 0.2126 * chan(substr(hex, 2, 2)) + 0.7152 * chan(substr(hex, 4, 2)) + 0.0722 * chan(substr(hex, 6, 2))
        print (lum > 0.4) ? 1 : 0
      }' 2>/dev/null || echo 0)
  fi
fi

if ((IS_LIGHT)); then
  GTK_THEME_NAME="Adwaita"
  gsettings set org.gnome.desktop.interface color-scheme "prefer-light"
else
  GTK_THEME_NAME="Adwaita-dark"
  gsettings set org.gnome.desktop.interface color-scheme "prefer-dark"
fi

gsettings set org.gnome.desktop.interface gtk-theme "$GTK_THEME_NAME"

# Update gtk-3.0 and gtk-4.0 settings.ini (some apps read these instead of gsettings)
#
# This used to be a mkdir followed by `[[ -f settings.ini ]] && sed`, and
# nothing in hyprsimple has ever created settings.ini. So the mkdir made the
# directory, the test then failed, and the block wrote nothing on every theme
# switch. Measured on a live machine: ~/.config/gtk-3.0 and ~/.config/gtk-4.0
# both present and both empty, on an install that had switched themes many
# times. The apps the comment above is about were reading nothing.
#
# Three cases, because the file belongs to the user when it exists:
#   absent          write a minimal one
#   has the key     replace that line, keeping the rest
#   lacks the key   add it under [Settings], keeping the rest
set_gtk_theme_name() {
  local file="$1" name="$2"

  if [[ ! -f $file ]]; then
    printf '[Settings]\ngtk-theme-name=%s\n' "$name" >"$file"
    return 0
  fi

  local tmp="$file.hyprsimple.$$"
  awk -v name="$name" '
    /^[[:space:]]*\[/ {
      if (in_settings && !done) { print "gtk-theme-name=" name; done = 1 }
      in_settings = ($0 ~ /^[[:space:]]*\[Settings\][[:space:]]*$/)
      if (in_settings) seen_settings = 1
      print
      next
    }
    in_settings && /^[[:space:]]*gtk-theme-name[[:space:]]*=/ {
      if (!done) { print "gtk-theme-name=" name; done = 1 }
      next
    }
    { print }
    END {
      if (!done) {
        if (in_settings) print "gtk-theme-name=" name
        else if (!seen_settings) { print ""; print "[Settings]"; print "gtk-theme-name=" name }
      }
    }
  ' "$file" >"$tmp" || { rm -f "$tmp"; return 0; }

  if [[ -s $tmp ]]; then
    mv -f "$tmp" "$file"
  else
    rm -f "$tmp"
  fi
}

set_gtk_setting() {
  local file="$1" key="$2" value="$3"

  if [[ ! -f $file ]]; then
    printf '[Settings]\n%s=%s\n' "$key" "$value" >"$file"
    return 0
  fi

  local tmp="$file.hyprsimple.$$"
  awk -v key="$key" -v val="$value" '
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

# Icon theme (icons.theme = omarchy style, icon-theme = hyprsimple style)
ICON_THEME=""
if [[ -f "$THEME_PATH/icons.theme" ]]; then
  ICON_THEME="$(cat "$THEME_PATH/icons.theme")"
elif [[ -f "$THEME_PATH/icon-theme" ]]; then
  ICON_THEME="$(cat "$THEME_PATH/icon-theme")"
fi

if [[ -n $ICON_THEME ]]; then
  gsettings set org.gnome.desktop.interface icon-theme "$ICON_THEME"
fi

# Replace one export in uwsm/env rather than appending another. The file is
# read once at login, so a second export of the same name would win silently
# and the file would grow a line per theme switch.
set_session_env() {
  local name="$1" value="$2"
  local file="$HOME/.config/uwsm/env"
  [[ -f $file ]] || return 0
  local tmp="$file.tmp.$$"
  grep -v "^export $name=" "$file" >"$tmp" || true
  printf 'export %s=%s\n' "$name" "$value" >>"$tmp"
  mv "$tmp" "$file"
}

# A cursor theme is a directory with a cursors/ subdirectory (XCursor) or a
# manifest.hl file (Hyprcursor) in one of the icon paths. Anything else is a
# name, not a theme.
cursor_theme_exists() {
  local name="$1" dir
  for dir in "$HOME/.local/share/icons" "$HOME/.icons" /usr/share/icons; do
    [[ -d $dir/$name/cursors || -f $dir/$name/manifest.hl ]] && return 0
  done
  return 1
}

if [[ -f "$THEME_PATH/cursor-theme" ]]; then
  CURSOR="$(cat "$THEME_PATH/cursor-theme")"
fi

if [[ -n ${CURSOR:-} ]] && ! cursor_theme_exists "$CURSOR"; then
  echo "theme-switcher: cursor theme '$CURSOR' is not installed, leaving the cursor alone" >&2
  notify-send "Theme Manager" "Cursor theme '$CURSOR' is not installed, so the cursor was left as it is" >/dev/null 2>&1
  CURSOR=""
fi

if [[ -n ${CURSOR:-} ]]; then
  gsettings set org.gnome.desktop.interface cursor-theme "$CURSOR" 2>/dev/null || true
  gsettings set org.gnome.desktop.interface cursor-size 24 2>/dev/null || true
  [[ -z "$THEME_SWITCHER_NO_RELOAD" ]] && hyprctl setcursor "$CURSOR" 24
  set_session_env XCURSOR_THEME "$CURSOR"
  set_session_env HYPRCURSOR_THEME "$CURSOR"
  for icon_default_dir in "$HOME/.icons/default" "$HOME/.local/share/icons/default"; do
    mkdir -p "$icon_default_dir"
    printf '[Icon Theme]\nInherits=%s\n' "$CURSOR" >"$icon_default_dir/index.theme"
  done
fi

for gtk_dir in "$HOME/.config/gtk-3.0" "$HOME/.config/gtk-4.0"; do
  mkdir -p "$gtk_dir"
  set_gtk_theme_name "$gtk_dir/settings.ini" "$GTK_THEME_NAME"
  [[ -n $ICON_THEME ]] && set_gtk_setting "$gtk_dir/settings.ini" "gtk-icon-theme-name" "$ICON_THEME"
  if [[ -n ${CURSOR:-} ]]; then
    set_gtk_setting "$gtk_dir/settings.ini" "gtk-cursor-theme-name" "$CURSOR"
    set_gtk_setting "$gtk_dir/settings.ini" "gtk-cursor-theme-size" "24"
  fi
done

# 11. Reload Services (skipped during install via THEME_SWITCHER_NO_RELOAD=1)
if [[ -z "$THEME_SWITCHER_NO_RELOAD" ]]; then
  hyprctl reload

  # A theme with no wallpaper leaves the one on screen where it is.
  [[ -n $SHOW ]] && show_wallpaper "$SHOW"

  # The wallpaper's own file, not the copy in the cache. That copy keeps one
  # name for every theme, and the notification showed the picture it had first
  # read under that name: nord announced with gruvbox's wallpaper.
  notify-send "Theme Manager" "Theme '$THEME' applied!" -i "${WALLPAPER:-$CACHE_DIR/current_wallpaper}"

  # Before the user's hooks, which may take their time.
  if ((TRANSITION)); then
    end_transition
    trap - EXIT
  fi
fi

# Your own hooks, after everything above has been applied.
"$HOME/.local/bin/hyprsimple-hook.sh" theme-set "$THEME" || true
