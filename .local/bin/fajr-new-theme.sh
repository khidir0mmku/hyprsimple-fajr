#!/bin/bash
# Create a user theme from a single wallpaper image.
# Stores wallpaper.<ext>, palette.json, and theme.lua under
# ~/.config/hypr/user/themes/<theme-name>/ (overridable via USER_THEMES_DIR).

set -uo pipefail

usage() {
  echo "Usage: fajr-new-theme.sh [--interactive] [--no-apply] [--mode dark|light] <theme-name> <path-to-wallpaper>"
}

notify_err() {
  local message="$1"
  echo "fajr-new-theme: $message" >&2
  if command -v notify-send >/dev/null 2>&1; then
    notify-send -u critical "Theme Creator" "$message" >/dev/null 2>&1 || true
  fi
}

INTERACTIVE=0
NO_APPLY=0
MODE="dark"
MODE_SET=0
POSITIONAL=()

while (($# > 0)); do
  case "$1" in
    -h | --help)
      usage
      exit 0
      ;;
    -i | --interactive)
      INTERACTIVE=1
      shift
      ;;
    --no-apply)
      NO_APPLY=1
      shift
      ;;
    -m | --mode)
      if (($# < 2)); then
        notify_err "Missing value for $1 (expected dark or light)."
        usage >&2
        exit 1
      fi
      MODE="$2"
      MODE_SET=1
      shift 2
      ;;
    --mode=*)
      MODE="${1#*=}"
      MODE_SET=1
      shift
      ;;
    --)
      shift
      POSITIONAL+=("$@")
      break
      ;;
    -*)
      notify_err "Unknown option: $1"
      usage >&2
      exit 1
      ;;
    *)
      POSITIONAL+=("$1")
      shift
      ;;
  esac
done

if ((INTERACTIVE == 1)); then
  if ((${#POSITIONAL[@]} < 1)) || [[ -z ${POSITIONAL[0]:-} ]]; then
    read -r -p "Theme name: " prompt_name || exit 1
    POSITIONAL[0]="$prompt_name"
  fi
  if ((${#POSITIONAL[@]} < 2)) || [[ -z ${POSITIONAL[1]:-} ]]; then
    read -r -e -p "Wallpaper path (.jpg/.png/.webp): " prompt_wallpaper || exit 1
    prompt_wallpaper="${prompt_wallpaper#"${prompt_wallpaper%%[![:space:]]*}"}"
    prompt_wallpaper="${prompt_wallpaper%"${prompt_wallpaper##*[![:space:]]}"}"
    if [[ ($prompt_wallpaper == \'*\' && ${#prompt_wallpaper} -ge 2) || ($prompt_wallpaper == \"*\" && ${#prompt_wallpaper} -ge 2) ]]; then
      prompt_wallpaper="${prompt_wallpaper:1:${#prompt_wallpaper}-2}"
    fi
    POSITIONAL[1]="$prompt_wallpaper"
  fi
  if ((MODE_SET == 0)); then
    read -r -p "Palette mode [dark/light] (default: $MODE): " prompt_mode || true
    [[ -n ${prompt_mode:-} ]] && MODE="$prompt_mode"
  fi
fi

case "$MODE" in
  dark | light) ;;
  *)
    notify_err "Invalid mode '$MODE' (expected 'dark' or 'light')."
    usage >&2
    exit 1
    ;;
esac

if ((${#POSITIONAL[@]} != 2)); then
  notify_err "Expected <theme-name> and <path-to-wallpaper>."
  usage >&2
  exit 1
fi

RAW_NAME="${POSITIONAL[0]}"
WALLPAPER_INPUT="${POSITIONAL[1]}"

# Sanitize theme name: lowercase, spaces/underscores to hyphens, keep [a-z0-9-].
THEME_NAME=$(printf '%s' "$RAW_NAME" |
  tr '[:upper:]' '[:lower:]' |
  sed -E 's/[[:space:]_]+/-/g; s/[^a-z0-9-]+//g; s/-+/-/g; s/^-+//; s/-+$//')

if [[ -z $THEME_NAME ]]; then
  notify_err "Theme name '$RAW_NAME' is empty after sanitizing."
  exit 1
fi

if [[ $THEME_NAME == "templates" || $THEME_NAME == "templates.user" ]]; then
  notify_err "Theme name '$THEME_NAME' is reserved."
  exit 1
fi

# Expand leading ~/ to $HOME/.
# shellcheck disable=SC2088  # matching a literal ~/ prefix before replacing it with $HOME/
if [[ $WALLPAPER_INPUT == "~/"* ]]; then
  WALLPAPER_INPUT="$HOME/${WALLPAPER_INPUT#~/}"
fi

if [[ ! -f $WALLPAPER_INPUT || ! -r $WALLPAPER_INPUT || ! -s $WALLPAPER_INPUT ]]; then
  notify_err "Wallpaper file is missing, unreadable, or empty: $WALLPAPER_INPUT"
  exit 1
fi

EXT="${WALLPAPER_INPUT##*.}"
EXT="${EXT,,}"
case "$EXT" in
  jpg | jpeg | png | webp) ;;
  *)
    notify_err "Unsupported wallpaper format '.$EXT' (supported: jpg, jpeg, png, webp)."
    exit 1
    ;;
esac

if ! command -v jq >/dev/null 2>&1; then
  notify_err "Missing required dependency: jq."
  exit 1
fi

EXTRACTOR=""
if command -v matugen >/dev/null 2>&1; then
  EXTRACTOR="matugen"
elif command -v wallust >/dev/null 2>&1; then
  EXTRACTOR="wallust"
else
  notify_err "No palette extractor found. Install matugen (preferred) or wallust, e.g. 'fajr-extras install matugen'."
  exit 1
fi

WORK_DIR=$(mktemp -d) || {
  notify_err "Could not create temporary directory."
  exit 1
}
trap 'rm -rf "${WORK_DIR:?}"' EXIT

STAGED_WALLPAPER="$WORK_DIR/wallpaper.$EXT"
if ! cp -- "$WALLPAPER_INPUT" "$STAGED_WALLPAPER"; then
  notify_err "Failed to copy wallpaper: $WALLPAPER_INPUT"
  exit 1
fi

extract_with_matugen() {
  local raw_json="$WORK_DIR/matugen-raw.json"
  local err_log="$WORK_DIR/matugen.err"
  local -a matugen_args=(image -q --dry-run --json hex -m "$MODE")

  if matugen image --help 2>&1 | grep -q -- '--source-color-index'; then
    matugen_args+=(--source-color-index 0)
  fi

  if ! matugen "${matugen_args[@]}" "$STAGED_WALLPAPER" >"$raw_json" 2>"$err_log"; then
    local detail
    detail=$(head -n 3 "$err_log" 2>/dev/null | tr '\n' ' ')
    notify_err "matugen failed to extract palette.${detail:+ $detail}"
    return 1
  fi

  jq -e --arg mode "$MODE" '
    def as_hex:
      if type == "string" then
        ascii_downcase | if test("^#[0-9a-f]{6}$") then . else empty end
      else
        empty
      end;
    def pick($k):
      (.colors[$mode][$k]? | as_hex)
      // (.colors[$k][$mode].color? | as_hex)
      // (.colors[$k][$mode]? | as_hex)
      // (.colors[$k].default.color? | as_hex)
      // (.colors[$k].default? | as_hex)
      // (.colors.default[$k]? | as_hex)
      // empty;
    {
      primary: (pick("primary") // null),
      surface: (pick("surface_container") // pick("surface_container_low") // pick("surface") // null),
      surface_dim: (pick("surface_dim") // pick("background") // pick("surface") // null),
      accent: (pick("tertiary") // pick("secondary") // pick("primary") // null),
      text: (pick("on_surface") // pick("on_background") // null),
      text_muted: (pick("on_surface_variant") // pick("outline") // null),
      border_active: (pick("primary") // null),
      border_inactive: (pick("outline_variant") // pick("outline") // pick("surface_variant") // null)
    }
  ' "$raw_json" >"$WORK_DIR/palette.json" 2>"$err_log" || {
    local detail
    detail=$(head -n 3 "$err_log" 2>/dev/null | tr '\n' ' ')
    notify_err "Failed to parse matugen JSON output.${detail:+ $detail}"
    return 1
  }
}

extract_with_wallust() {
  local wdir="$WORK_DIR/wallust"
  local raw_json="$WORK_DIR/wallust-raw.json"
  local err_log="$WORK_DIR/wallust.err"
  local i

  mkdir -p "$wdir/templates"
  {
    printf '{\n'
    printf '  "background": "{{background}}",\n'
    printf '  "foreground": "{{foreground}}",\n'
    printf '  "cursor": "{{cursor}}",\n'
    for i in $(seq 0 14); do
      printf '  "color%d": "{{color%d}}",\n' "$i" "$i"
    done
    printf '  "color15": "{{color15}}"\n'
    printf '}\n'
  } >"$wdir/templates/palette.json.tpl"

  cat >"$wdir/wallust.toml" <<EOF
palette = "$MODE"

[templates]
palette.template = "palette.json.tpl"
palette.target = "$raw_json"
EOF

  if ! wallust run -q -s --no-hooks -d "$wdir" "$STAGED_WALLPAPER" >/dev/null 2>"$err_log"; then
    local detail
    detail=$(head -n 3 "$err_log" 2>/dev/null | tr '\n' ' ')
    notify_err "wallust failed to extract palette.${detail:+ $detail}"
    return 1
  fi

  if [[ ! -s $raw_json ]]; then
    notify_err "wallust did not write expected palette output."
    return 1
  fi

  jq -e '
    def as_hex:
      if type == "string" then
        ascii_downcase | if test("^#[0-9a-f]{6}$") then . else empty end
      else
        empty
      end;
    def pick($k): (.[$k]? | as_hex) // empty;
    {
      primary: (pick("color4") // pick("color6") // pick("color2") // null),
      surface: (pick("color0") // pick("background") // null),
      surface_dim: (pick("background") // null),
      accent: (pick("color5") // pick("color6") // pick("color3") // null),
      text: (pick("foreground") // null),
      text_muted: (pick("color8") // pick("color7") // null),
      border_active: (pick("color4") // pick("color6") // pick("color2") // null),
      border_inactive: (pick("color8") // pick("color0") // null)
    }
  ' "$raw_json" >"$WORK_DIR/palette.json" 2>"$err_log" || {
    local detail
    detail=$(head -n 3 "$err_log" 2>/dev/null | tr '\n' ' ')
    notify_err "Failed to parse wallust output.${detail:+ $detail}"
    return 1
  }
}

if [[ $EXTRACTOR == "matugen" ]]; then
  extract_with_matugen || exit 1
else
  extract_with_wallust || exit 1
fi

# Validate that every required key exists and is a lowercase #rrggbb hex string.
if ! jq -e '
  . as $root |
  ["primary","surface","surface_dim","accent","text","text_muted","border_active","border_inactive"] |
  all(. as $k | ($root | has($k)) and ($root[$k] | type == "string" and test("^#[0-9a-f]{6}$")))
' "$WORK_DIR/palette.json" >/dev/null 2>&1; then
  notify_err "Extracted palette is missing required colors or contains invalid hex values."
  exit 1
fi

# Normalize key formatting and lowercase values.
jq '{
  primary: (.primary | ascii_downcase),
  surface: (.surface | ascii_downcase),
  surface_dim: (.surface_dim | ascii_downcase),
  accent: (.accent | ascii_downcase),
  text: (.text | ascii_downcase),
  text_muted: (.text_muted | ascii_downcase),
  border_active: (.border_active | ascii_downcase),
  border_inactive: (.border_inactive | ascii_downcase)
}' "$WORK_DIR/palette.json" >"$WORK_DIR/palette.norm.json" &&
  mv -f "$WORK_DIR/palette.norm.json" "$WORK_DIR/palette.json"

read_hex() {
  jq -r --arg k "$1" '.[$k]' "$WORK_DIR/palette.json"
}

PRIMARY=$(read_hex primary)
SURFACE=$(read_hex surface)
SURFACE_DIM=$(read_hex surface_dim)
ACCENT=$(read_hex accent)
TEXT=$(read_hex text)
TEXT_MUTED=$(read_hex text_muted)
BORDER_ACTIVE=$(read_hex border_active)
BORDER_INACTIVE=$(read_hex border_inactive)

cat >"$WORK_DIR/theme.lua" <<EOF
-- Generated by fajr-new-theme.sh from palette.json
local palette = {
  primary = "$PRIMARY",
  surface = "$SURFACE",
  surface_dim = "$SURFACE_DIM",
  accent = "$ACCENT",
  text = "$TEXT",
  text_muted = "$TEXT_MUTED",
  border_active = "$BORDER_ACTIVE",
  border_inactive = "$BORDER_INACTIVE",
  active_border = "rgb(${BORDER_ACTIVE#\#})",
  inactive_border = "rgb(${BORDER_INACTIVE#\#})",
}

if type(hl) == "table" and type(hl.config) == "function" then
  hl.config({
    general = {
      col = {
        active_border = palette.active_border,
        inactive_border = palette.inactive_border,
      },
    },
  })
end

return palette
EOF

USER_THEMES_BASE="${USER_THEMES_DIR:-$HOME/.config/hypr/user/themes}"
TARGET_DIR="$USER_THEMES_BASE/$THEME_NAME"
if ! mkdir -p "$TARGET_DIR"; then
  notify_err "Could not create theme directory: $TARGET_DIR"
  exit 1
fi

# Keep only the newly selected wallpaper.<ext> in the theme directory.
find "$TARGET_DIR" -maxdepth 1 -type f \
  \( -iname 'wallpaper.jpg' -o -iname 'wallpaper.jpeg' -o -iname 'wallpaper.png' -o -iname 'wallpaper.webp' \) \
  -delete

mv -f "$STAGED_WALLPAPER" "$TARGET_DIR/wallpaper.$EXT"
mv -f "$WORK_DIR/palette.json" "$TARGET_DIR/palette.json"
mv -f "$WORK_DIR/theme.lua" "$TARGET_DIR/theme.lua"

if ((NO_APPLY == 0)) && [[ ${FAJR_NEW_THEME_NO_APPLY:-0} != "1" ]]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  SWITCHER="$HOME/.local/bin/theme-switcher.sh"
  [[ -x $SWITCHER || -f $SWITCHER ]] || SWITCHER="$SCRIPT_DIR/theme-switcher.sh"
  if [[ -f $SWITCHER ]]; then
    if ! USER_THEMES_DIR="$USER_THEMES_BASE" bash "$SWITCHER" "$THEME_NAME"; then
      notify_err "Created theme '$THEME_NAME', but applying it failed."
      exit 1
    fi
  else
    notify_err "Created theme '$THEME_NAME', but theme-switcher.sh was not found."
    exit 1
  fi
fi

echo "Created user theme '$THEME_NAME' in $TARGET_DIR"
