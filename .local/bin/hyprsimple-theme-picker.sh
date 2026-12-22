#!/bin/bash

# Emit one row per theme for the bar's theme picker:
#
#   theme directory name <TAB> display name and colour swatches <TAB> wallpaper
#
# The key is the directory name, so the picker returns something usable directly
# and no display string is transformed back into an identifier.

if [[ -z ${USER_THEMES_DIR+x} ]]; then
  if [[ ${THEMES_DIR+x} == x ]]; then
    USER_THEMES_DIR=""
  else
    USER_THEMES_DIR="$HOME/.config/hypr/user/themes"
  fi
fi
THEMES_DIR="${THEMES_DIR:-$HOME/.config/hypr/themes}"

# background, foreground, accent, color1. Not the ANSI spread: accent and
# color4 are the same value in 12 of the 16 shipped themes, so a swatch was
# wasted on most of them. These four are also what the interface itself uses,
# which the wallpaper does not tell you.
swatches_for() {
  local colors="$1" key hex out=""
  [[ -f $colors ]] || return
  for key in background foreground accent color1; do
    hex=$(sed -n "s/^${key}[[:space:]]*=[[:space:]]*\"\\([^\"]*\\)\".*/\\1/p" "$colors" | head -n 1)
    [[ -n $hex ]] && out+="<span background='$hex'>  </span>"
  done
  printf '%s' "$out"
}

palette_swatches_for() {
  local palette="$1" pkey hex out=""
  [[ -f $palette ]] || return
  for pkey in surface_dim text primary accent; do
    hex=""
    if command -v jq >/dev/null 2>&1; then
      hex=$(jq -r --arg k "$pkey" '.[$k] // empty' "$palette" 2>/dev/null)
    else
      hex=$(sed -n "s/.*\"${pkey}\"[[:space:]]*:[[:space:]]*\"\\(#[0-9A-Fa-f]\\{6\\}\\)\".*/\\1/p" "$palette" | head -n 1)
    fi
    [[ -n $hex ]] && out+="<span background='$hex'>  </span>"
  done
  printf '%s' "$out"
}

wallpaper_for_theme() {
  local dir="$1" wp=""
  # -L, so a wallpaper that is a symlink counts. Without it every theme whose
  # backgrounds hold a link had no wallpaper at all: find -type f does not match
  # a symlink, and the themes added with the colorscheme catalogue share one
  # image that way until they have their own.
  if [[ -d "$dir/backgrounds" ]]; then
    wp=$(find -L "$dir/backgrounds" -maxdepth 1 -type f \
      \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) 2>/dev/null | sort | head -n 1)
  fi
  if [[ -z $wp ]]; then
    wp=$(find -L "$dir" -maxdepth 1 -type f \
      \( -iname 'wallpaper.jpg' -o -iname 'wallpaper.jpeg' -o -iname 'wallpaper.png' -o -iname 'wallpaper.webp' \) 2>/dev/null | sort | head -n 1)
  fi
  printf '%s' "$wp"
}

declare -A THEME_PATHS=()
scan_themes_dir() {
  local base="$1" dir name
  [[ -n $base && -d $base ]] || return 0
  for dir in "$base"/*/; do
    [[ -d $dir ]] || continue
    name=$(basename "$dir")
    # templates holds the render inputs and templates.user holds a user's
    # overrides of them. Neither is a theme.
    [[ $name == templates || $name == templates.user ]] && continue
    THEME_PATHS["$name"]="${dir%/}"
  done
}

# User themes are scanned second so a user theme overrides a same-named built-in theme.
scan_themes_dir "$THEMES_DIR"
scan_themes_dir "$USER_THEMES_DIR"

while IFS= read -r name; do
  [[ -n $name ]] || continue
  dir="${THEME_PATHS[$name]}"
  if [[ -f "$dir/colors.toml" ]]; then
    swatches=$(swatches_for "$dir/colors.toml")
  elif [[ -f "$dir/palette.json" ]]; then
    swatches=$(palette_swatches_for "$dir/palette.json")
  else
    swatches=""
  fi
  wallpaper=$(wallpaper_for_theme "$dir")
  printf '%s\t%s  %s\t%s\n' "$name" "$swatches" "${name//-/ }" "$wallpaper"
done < <(printf '%s\n' "${!THEME_PATHS[@]}" | sort)
