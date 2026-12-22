#!/bin/bash

# Puts a theme's generated files where the programs that read them look.
#
# Sourced by both callers, because there are two and they disagreed. A theme
# switch delivered all eight generated files. hyprsimple-update.sh re-rendered
# every theme when a template changed and then copied two of them, so a change
# to btop.theme.tpl or ghostty.conf.tpl was rendered, stamped as done, and
# never reached the program it was for until the user happened to switch theme.
# The update's own comment said "a template change now reaches every theme on
# the next update, so no future template needs a migration to deliver it",
# which was true of six templates out of eight.
#
# One function, so a template added later is delivered by both or by neither.
#
# Delivery only. The wallpaper, the GTK and icon settings and the reloads stay
# with their callers: switching theme should change the wallpaper, and an
# update should not.

palette_hex() {
  local file="$1" pkey="$2" fallback="${3:-}" val=""
  if [[ -f $file ]]; then
    if command -v jq >/dev/null 2>&1; then
      val=$(jq -r --arg k "$pkey" '.[$k] // empty' "$file" 2>/dev/null || true)
    else
      val=$(sed -n "s/.*\"${pkey}\"[[:space:]]*:[[:space:]]*\"\\(#[0-9A-Fa-f]\\{6\\}\\)\".*/\\1/p" "$file" | head -n 1)
    fi
  fi
  if [[ $val =~ ^#[0-9A-Fa-f]{6}$ ]]; then
    printf '%s' "${val,,}"
  else
    printf '%s' "$fallback"
  fi
}

palette_hex_to_rgb() {
  local hex="${1#\#}"
  printf '%d,%d,%d' "0x${hex:0:2}" "0x${hex:2:2}" "0x${hex:4:2}"
}

write_quickshell_theme() {
  local src="$1"
  # Copied, not symlinked. A running shell watches this path for changes, and
  # Quickshell's FileView reports a file rewritten in place but not a symlink
  # pointed somewhere new, so a link would leave the old colours on screen until
  # the shell restarted. The directory is made here because quickshell is not
  # something hyprsimple installs.
  mkdir -p "$HOME/.config/quickshell"
  cp "$src" "$HOME/.config/quickshell/theme-active.json"
}

deliver_palette_configs() {
  local THEME_PATH="$1"
  local GEN="$THEME_PATH/generated"
  local PALETTE="$THEME_PATH/palette.json"
  [[ -f $PALETTE ]] || return 0

  local primary surface surface_dim accent text text_muted border_active border_inactive
  primary=$(palette_hex "$PALETTE" primary "#7aa2f7")
  surface=$(palette_hex "$PALETTE" surface "#1d202f")
  surface_dim=$(palette_hex "$PALETTE" surface_dim "#24283b")
  accent=$(palette_hex "$PALETTE" accent "#bb9af7")
  text=$(palette_hex "$PALETTE" text "#c0caf5")
  text_muted=$(palette_hex "$PALETTE" text_muted "#606683")
  border_active=$(palette_hex "$PALETTE" border_active "$primary")
  border_inactive=$(palette_hex "$PALETTE" border_inactive "#414868")

  if [[ ! -f "$GEN/hyprlock.conf" ]]; then
    local bg_rgb fg_rgb accent_rgb
    bg_rgb=$(palette_hex_to_rgb "$surface_dim")
    fg_rgb=$(palette_hex_to_rgb "$text")
    accent_rgb=$(palette_hex_to_rgb "$primary")
    mkdir -p "$HOME/.config/hypr"
    cat >"$HOME/.config/hypr/theme-hyprlock.conf" <<EOF
\$color = rgba(${bg_rgb}, 1.0)
\$inner_color = rgba(${bg_rgb}, 0.8)
\$outer_color = rgba(${fg_rgb}, 1.0)
\$font_color = rgba(${fg_rgb}, 1.0)
\$check_color = rgba(${accent_rgb}, 1.0)
EOF
  fi

  if [[ ! -f "$GEN/quickshell-colors.json" ]]; then
    local tmp_qs
    tmp_qs=$(mktemp) || return 0
    cat >"$tmp_qs" <<EOF
{
  "background": "$surface_dim",
  "surface": "$surface",
  "surface_dim": "$surface_dim",
  "foreground": "$text",
  "text": "$text",
  "text_muted": "$text_muted",
  "primary": "$primary",
  "accent": "$primary",
  "accent_dim": "$border_inactive",
  "secondary": "$accent",
  "success": "$accent",
  "warning": "$accent",
  "danger": "#f7768e",
  "info": "$primary",
  "muted": "$text_muted",
  "border": "$border_inactive",
  "border_active": "$border_active",
  "border_inactive": "$border_inactive"
}
EOF
    write_quickshell_theme "$tmp_qs"
    rm -f "$tmp_qs"
  fi
}

deliver_theme_configs() {
  local THEME_PATH="$1"
  local GEN="$THEME_PATH/generated"

  # 2. Update Hyprland colors
  if [[ -f "$GEN/hyprland-colors.lua" ]]; then
    ln -sf "$GEN/hyprland-colors.lua" "$HOME/.config/hypr/theme-active.lua"
  elif [[ -f "$THEME_PATH/theme.lua" ]]; then
    ln -sf "$THEME_PATH/theme.lua" "$HOME/.config/hypr/theme-active.lua"
  elif [[ -f "$THEME_PATH/hypr/colors.lua" ]]; then
    ln -sf "$THEME_PATH/hypr/colors.lua" "$HOME/.config/hypr/theme-active.lua"
  fi

  # 5. Update Ghostty theme
  local GHOSTTY_CONFIG="$HOME/.config/ghostty/config"
  if [[ -f "$GHOSTTY_CONFIG" ]]; then
    # Remove old color/palette/theme lines, keep non-color settings.
    #
    # The whitespace is matched the way ghostty matches it, not the way
    # hyprsimple happens to write it. This pattern required exactly "key = ", so
    # a line written any other way ghostty accepts survived every theme switch:
    #
    #   theme=gruvbox        kept, and "theme = kanagawa" appended after it
    #   theme  =  gruvbox    kept
    #     theme = gruvbox    kept
    #
    # All three validate, checked with `ghostty +validate-config`. The header of
    # the shipped config promises these lines are removed and rewritten, so
    # someone who set their own theme was told it would be replaced and instead
    # kept a dead line they could no longer see taking effect.
    grep -vE '^[[:space:]]*(background|foreground|cursor-color|cursor-text|selection-background|selection-foreground|palette|theme)[[:space:]]*=' "$GHOSTTY_CONFIG" > "$GHOSTTY_CONFIG.tmp"

    if [[ -f "$THEME_PATH/ghostty-theme" ]]; then
      # Use Ghostty's built-in theme
      echo "theme = $(cat "$THEME_PATH/ghostty-theme")" >> "$GHOSTTY_CONFIG.tmp"
    elif [[ -f "$GEN/ghostty.conf" ]]; then
      # Fallback to template-generated colors
      cat "$GEN/ghostty.conf" >> "$GHOSTTY_CONFIG.tmp"
    elif [[ -f "$THEME_PATH/palette.json" ]]; then
      local g_bg g_fg g_primary
      g_bg=$(palette_hex "$THEME_PATH/palette.json" surface_dim "#24283b")
      g_fg=$(palette_hex "$THEME_PATH/palette.json" text "#c0caf5")
      g_primary=$(palette_hex "$THEME_PATH/palette.json" primary "#7aa2f7")
      cat >>"$GHOSTTY_CONFIG.tmp" <<EOF
background = $g_bg
foreground = $g_fg
cursor-color = $g_primary
selection-background = $g_primary
selection-foreground = $g_bg
EOF
    fi

    mv "$GHOSTTY_CONFIG.tmp" "$GHOSTTY_CONFIG"

    # Reload Ghostty config
    busctl --user call com.mitchellh.ghostty /com/mitchellh/ghostty org.gtk.Actions Activate "sava{sv}" "reload-config" 0 0 2>/dev/null
  fi

  # 6. Update Hyprlock theme colors
  if [[ -f "$GEN/hyprlock.conf" ]]; then
    cp "$GEN/hyprlock.conf" "$HOME/.config/hypr/theme-hyprlock.conf"
  fi

  # 8. Update btop theme
  #
  # Copying the theme into place was never enough: btop only reads the file its
  # own config names, and nothing set that. hyprsimple installs btop, install.sh
  # creates the themes directory, every theme renders a btop.theme and every
  # switch copied one here, and btop.conf still said color_theme = "Default",
  # which is what btop writes for itself on first run. The themed btop has never
  # worked on any install.
  #
  # btop names a theme by its filename without the extension, so the file written
  # below is selected as "current".
  if [[ -f "$GEN/btop.theme" ]]; then
    mkdir -p "$HOME/.config/btop/themes"
    cp "$GEN/btop.theme" "$HOME/.config/btop/themes/current.theme"

    local BTOP_CONF="$HOME/.config/btop/btop.conf"
    if [[ ! -f $BTOP_CONF ]]; then
      # btop fills in every key it does not find, so naming the theme is enough.
      printf 'color_theme = "current"\n' >"$BTOP_CONF"
    elif grep -q '^color_theme = ' "$BTOP_CONF"; then
      # Replaced rather than appended: btop reads the file top to bottom and a
      # second assignment would win, and the file would grow a line per switch.
      sed -i 's|^color_theme = .*|color_theme = "current"|' "$BTOP_CONF"
    else
      printf 'color_theme = "current"\n' >>"$BTOP_CONF"
    fi
  fi

  # 9. Update Quickshell colors
  if [[ -f "$GEN/quickshell-colors.json" ]]; then
    write_quickshell_theme "$GEN/quickshell-colors.json"
  fi

  # User themes carry palette.json instead of template-generated outputs.
  deliver_palette_configs "$THEME_PATH"
}
