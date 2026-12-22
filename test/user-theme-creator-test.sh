#!/bin/bash
# Tests the 1-Wallpaper-to-Theme creator system, dual-directory picker and
# switcher integration, Lua pcall safety, migration, and Quickshell separation.
# Never touches the real ~/.config or running compositor.

set -uo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="$REPO/.local/bin"
QML="$REPO/default/quickshell"
MIGRATION="$REPO/migrations/1797907845.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "${TMP:?}"' EXIT

must_be_fixture() {
  if [[ -z ${1:-} || $1 != "$TMP"/* ]]; then
    printf 'not ok - refusing to operate outside fixture: %s\n' "${1:-<empty>}" >&2
    exit 1
  fi
}

failures=0
pass() { printf 'ok - %s\n' "$1"; }
fail() { printf 'not ok - %s\n' "$1" >&2; failures=$((failures + 1)); }
check() {
  if [[ $2 == "$3" ]]; then pass "$1"
  else printf 'not ok - %s (want %s, got %s)\n' "$1" "$3" "$2" >&2; failures=$((failures + 1)); fi
}
for helper in pass fail check; do
  declare -F "$helper" >/dev/null || { printf 'not ok - helper %s missing\n' "$helper" >&2; exit 1; }
done

# ---- fixtures and stubs ------------------------------------------------------

STUB="$TMP/stub"
mkdir -p "$STUB"

cat >"$STUB/qs" <<'STUBEOF'
#!/bin/bash
printf 'qs %s\n' "$*" >>"$CALL_LOG"
[[ $* == *themeTransitionReady* ]] && echo "true"
exit 0
STUBEOF
cat >"$STUB/hyprctl" <<'STUBEOF'
#!/bin/bash
printf 'hyprctl %s\n' "$*" >>"$CALL_LOG"
[[ $1 == cursorpos ]] && echo "100, 200"
exit 0
STUBEOF
cat >"$STUB/notify-send" <<'STUBEOF'
#!/bin/bash
printf 'notify-send %s\n' "$*" >>"$NOTIFY_LOG"
exit 0
STUBEOF
for tool in gsettings systemctl busctl pkill; do
  printf '#!/bin/bash\nexit 0\n' >"$STUB/$tool"
done
printf '#!/bin/bash\nexit 1\n' >"$STUB/pgrep"
chmod +x "$STUB"/*

H="$TMP/home"
must_be_fixture "$H"
mkdir -p "$H/.local/bin" "$H/.cache" "$H/.config/hypr/themes/builtin/backgrounds" \
  "$H/.config/hypr/user/themes" "$H/.config/ghostty" "$H/.config/uwsm"
cp "$BIN"/*.sh "$H/.local/bin/"
chmod +x "$H/.local/bin"/*.sh
printf 'font-size = 12\ntheme = old-theme\n' >"$H/.config/ghostty/config"
: >"$H/.config/uwsm/env"
cat >"$H/.config/hypr/themes/builtin/colors.toml" <<'EOF'
background = "#1a1b26"
foreground = "#c0caf5"
accent = "#7aa2f7"
color1 = "#f7768e"
color8 = "#444b6a"
EOF
printf 'fake-jpg\n' >"$H/.config/hypr/themes/builtin/backgrounds/0-wall.jpg"

SRC="$TMP/src"
mkdir -p "$SRC"
printf 'png-bytes\n' >"$SRC/dusk.png"
printf 'webp-bytes\n' >"$SRC/dawn.webp"
printf 'bad-bytes\n' >"$SRC/bad.bmp"

CALL_LOG="$TMP/calls"
NOTIFY_LOG="$TMP/notify"
: >"$CALL_LOG"
: >"$NOTIFY_LOG"

# ---- 1. CLI error handling ---------------------------------------------------

run_bare() {
  CALL_LOG="$CALL_LOG" NOTIFY_LOG="$NOTIFY_LOG" HOME="$H" \
    PATH="$STUB:/usr/bin:/bin" bash "$H/.local/bin/fajr-new-theme.sh" "$@"
}

out=$(run_bare --help 2>&1)
check "--help exits 0" "$?" "0"
check "--help prints Usage line" "$(grep -c '^Usage: fajr-new-theme\.sh ' <<<"$out")" "1"

run_bare >/dev/null 2>&1
check "missing args exits 1" "$?" "1"

run_bare only-name >/dev/null 2>&1
check "one arg exits 1" "$?" "1"

run_bare --mode sepia "Test" "$SRC/dusk.png" >/dev/null 2>&1
check "invalid --mode exits 1" "$?" "1"

run_bare "!!!" "$SRC/dusk.png" >/dev/null 2>&1
check "empty sanitized name exits 1" "$?" "1"

run_bare "templates" "$SRC/dusk.png" >/dev/null 2>&1
check "reserved name templates exits 1" "$?" "1"

run_bare "templates.user" "$SRC/dusk.png" >/dev/null 2>&1
check "reserved name templates.user exits 1" "$?" "1"

run_bare "Missing Img" "$SRC/nope.png" >/dev/null 2>&1
check "missing wallpaper file exits 1" "$?" "1"

run_bare "Bad Ext" "$SRC/bad.bmp" >/dev/null 2>&1
check "unsupported extension exits 1" "$?" "1"

# Missing extractor (no matugen, no wallust on PATH).
NOEXT="$TMP/noext"
mkdir -p "$NOEXT"
for t in bash cp mv rm mkdir find sed tr jq mktemp dirname basename grep head cat; do
  ln -s "$(command -v "$t")" "$NOEXT/$t"
done
ln -s "$STUB/notify-send" "$NOEXT/notify-send"
err=$(HOME="$H" CALL_LOG="$CALL_LOG" NOTIFY_LOG="$NOTIFY_LOG" PATH="$NOEXT" \
  bash "$H/.local/bin/fajr-new-theme.sh" "No Tool" "$SRC/dusk.png" 2>&1)
check "missing matugen/wallust exits 1" "$?" "1"
check "missing extractor error mentions matugen and wallust" \
  "$(grep -cE 'matugen.*wallust' <<<"$err")" "1"

# ---- 2. matugen v3 extraction + auto-apply -----------------------------------

MATV3="$TMP/matugen-v3"
mkdir -p "$MATV3"
cat >"$MATV3/matugen" <<'STUBEOF'
#!/bin/bash
printf 'matugen %s\n' "$*" >>"$CALL_LOG"
if [[ $1 == image && $2 == --help ]]; then
  echo "Usage: matugen image <IMAGE>"
  exit 0
fi
cat <<'JSON'
{
  "colors": {
    "dark": {
      "primary": "#AABBCC",
      "surface_container": "#1E2030",
      "surface_dim": "#141624",
      "tertiary": "#D08770",
      "on_surface": "#ECEFF4",
      "on_surface_variant": "#9AA5CE",
      "outline_variant": "#3B4261"
    }
  }
}
JSON
STUBEOF
chmod +x "$MATV3/matugen"

: >"$CALL_LOG"
: >"$NOTIFY_LOG"
CALL_LOG="$CALL_LOG" NOTIFY_LOG="$NOTIFY_LOG" HOME="$H" \
  PATH="$MATV3:$STUB:/usr/bin:/bin" \
  bash "$H/.local/bin/fajr-new-theme.sh" "  Fajr_Dawn  Sky!! " "$SRC/dusk.png" >/dev/null 2>&1
check "matugen v3 creation exits 0" "$?" "0"

T1="$H/.config/hypr/user/themes/fajr-dawn-sky"
check "theme name sanitized into user/themes/" "$([[ -d $T1 ]] && echo yes || echo no)" "yes"
check "strictly 3 files created in user theme dir" \
  "$(find "$T1" -maxdepth 1 -type f | wc -l | tr -d ' ')" "3"
check "wallpaper.png copied" "$(cat "$T1/wallpaper.png" 2>/dev/null)" "png-bytes"
check "palette.json has normalized lowercase primary" \
  "$(jq -r '.primary' "$T1/palette.json")" "#aabbcc"
check "palette.json has all 8 required keys" \
  "$(jq -r 'keys | sort | join(",")' "$T1/palette.json")" \
  "accent,border_active,border_inactive,primary,surface,surface_dim,text,text_muted"
check "theme-active.lua symlinked to user theme.lua" \
  "$(readlink "$H/.config/hypr/theme-active.lua")" "$T1/theme.lua"
check "theme-active.json is a regular file (not symlink) for FileView" \
  "$([[ -f $H/.config/quickshell/theme-active.json && ! -L $H/.config/quickshell/theme-active.json ]] && echo yes || echo no)" "yes"
check "theme-active.json has Quickshell background and accent" \
  "$(jq -r '.background + ":" + .accent' "$H/.config/quickshell/theme-active.json")" "#141624:#aabbcc"
check "theme-hyprlock.conf written with RGB check_color" \
  "$(grep -c 'check_color = rgba(170,187,204, 1.0)' "$H/.config/hypr/theme-hyprlock.conf")" "1"
check "Ghostty config updated with palette colors" \
  "$(grep -c '^background = #141624$' "$H/.config/ghostty/config")" "1"
check "old Ghostty theme line removed" \
  "$(grep -c 'old-theme' "$H/.config/ghostty/config")" "0"
check "current_wallpaper_path updated to bundled wallpaper.png" \
  "$(cat "$H/.cache/current_wallpaper_path")" "$T1/wallpaper.png"
check "hyprctl reload was invoked" \
  "$(grep -c '^hyprctl reload$' "$CALL_LOG")" "1"
check "Quickshell transition was invoked" \
  "$(grep -c 'beginThemeTransition' "$CALL_LOG")" "1"

if command -v lua >/dev/null 2>&1; then
  lua_out=$(lua -e '
    local applied = nil
    hl = { config = function(t) applied = t end }
    local p = dofile("'"$T1"'/theme.lua")
    print(p.primary .. "|" .. p.active_border .. "|" .. applied.general.col.inactive_border)
  ' 2>&1)
  check "generated theme.lua returns table and applies hl.config" \
    "$lua_out" "#aabbcc|rgb(aabbcc)|rgb(3b4261)"
fi

# ---- 3. matugen v4 extraction + extension replacement ------------------------

MATV4="$TMP/matugen-v4"
mkdir -p "$MATV4"
cat >"$MATV4/matugen" <<'STUBEOF'
#!/bin/bash
printf 'matugen %s\n' "$*" >>"$CALL_LOG"
if [[ $1 == image && $2 == --help ]]; then
  echo "  --source-color-index <INDEX>"
  exit 0
fi
cat <<'JSON'
{
  "colors": {
    "primary": { "dark": { "color": "#88c0d0" } },
    "surface_container": { "dark": { "color": "#2e3440" } },
    "surface_dim": { "dark": { "color": "#242933" } },
    "tertiary": { "dark": { "color": "#b48ead" } },
    "on_surface": { "dark": { "color": "#eceff4" } },
    "on_surface_variant": { "dark": { "color": "#d8dee9" } },
    "outline_variant": { "dark": { "color": "#4c566a" } }
  }
}
JSON
STUBEOF
chmod +x "$MATV4/matugen"

: >"$CALL_LOG"
CALL_LOG="$CALL_LOG" NOTIFY_LOG="$NOTIFY_LOG" HOME="$H" \
  PATH="$MATV4:$STUB:/usr/bin:/bin" \
  bash "$H/.local/bin/fajr-new-theme.sh" "Fajr Dawn Sky" "$SRC/dawn.webp" >/dev/null 2>&1
check "matugen v4 creation exits 0" "$?" "0"
check "matugen v4 received --source-color-index 0" \
  "$(grep -c -- '--source-color-index 0' "$CALL_LOG")" "1"
check "stale wallpaper.png removed when replaced by wallpaper.webp" \
  "$([[ ! -e $T1/wallpaper.png && -f $T1/wallpaper.webp ]] && echo yes || echo no)" "yes"
check "still strictly 3 files after regeneration" \
  "$(find "$T1" -maxdepth 1 -type f | wc -l | tr -d ' ')" "3"
check "palette.json updated from v4 schema" \
  "$(jq -r '.primary + ":" + .accent' "$T1/palette.json")" "#88c0d0:#b48ead"

# ---- 4. wallust fallback + --no-apply ----------------------------------------

WSTUB="$TMP/wallust-stub"
mkdir -p "$WSTUB"
cat >"$WSTUB/wallust" <<'STUBEOF'
#!/bin/bash
printf 'wallust %s\n' "$*" >>"$CALL_LOG"
wdir=""
while (($# > 0)); do
  if [[ $1 == -d ]]; then wdir="$2"; shift 2; else shift; fi
done
[[ -f "$wdir/wallust.toml" && -f "$wdir/templates/palette.json.tpl" ]] || exit 2
target=$(sed -n 's/^palette\.target = "\(.*\)"$/\1/p' "$wdir/wallust.toml")
sed \
  -e 's/{{background}}/#f0f2f5/g' \
  -e 's/{{foreground}}/#1e2028/g' \
  -e 's/{{cursor}}/#3b82f6/g' \
  -e 's/{{color0}}/#e2e8f0/g' \
  -e 's/{{color2}}/#16a34a/g' \
  -e 's/{{color3}}/#ca8a04/g' \
  -e 's/{{color4}}/#2563eb/g' \
  -e 's/{{color5}}/#7c3aed/g' \
  -e 's/{{color6}}/#0891b2/g' \
  -e 's/{{color7}}/#475569/g' \
  -e 's/{{color8}}/#64748b/g' \
  -e 's/{{color[0-9]*}}/#000000/g' \
  "$wdir/templates/palette.json.tpl" >"$target"
STUBEOF
chmod +x "$WSTUB/wallust"

: >"$CALL_LOG"
CALL_LOG="$CALL_LOG" NOTIFY_LOG="$NOTIFY_LOG" HOME="$H" \
  PATH="$WSTUB:$STUB:/usr/bin:/bin" \
  bash "$H/.local/bin/fajr-new-theme.sh" --no-apply --mode light "Morning Light" "$SRC/dusk.png" >/dev/null 2>&1
check "wallust fallback exits 0" "$?" "0"
T2="$H/.config/hypr/user/themes/morning-light"
check "wallust theme has 3 files" "$(find "$T2" -maxdepth 1 -type f | wc -l | tr -d ' ')" "3"
check "wallust palette primary and surface_dim mapped" \
  "$(jq -r '.primary + ":" + .surface_dim' "$T2/palette.json")" "#2563eb:#f0f2f5"
check "--no-apply skips theme-switcher reload" "$(grep -c '^hyprctl reload$' "$CALL_LOG")" "0"

# ---- 5. hyprsimple-theme-picker.sh dual scan & shadowing ---------------------

picker_out=$(HOME="$H" bash "$H/.local/bin/hyprsimple-theme-picker.sh")
check "picker lists built-in and both user themes" \
  "$(printf '%s\n' "$picker_out" | cut -f1 | paste -sd,)" "builtin,fajr-dawn-sky,morning-light"
check "picker emits palette.json swatches for user theme" \
  "$(printf '%s\n' "$picker_out" | grep '^fajr-dawn-sky	' | grep -c "background='#88c0d0'")" "1"
check "picker emits bundled wallpaper.webp for user theme" \
  "$(printf '%s\n' "$picker_out" | grep '^fajr-dawn-sky	' | cut -f3)" "$T1/wallpaper.webp"

# User theme shadows same-named built-in theme.
mkdir -p "$H/.config/hypr/user/themes/builtin"
cp "$T1/palette.json" "$H/.config/hypr/user/themes/builtin/palette.json"
cp "$SRC/dawn.webp" "$H/.config/hypr/user/themes/builtin/wallpaper.webp"
shadow_out=$(HOME="$H" bash "$H/.local/bin/hyprsimple-theme-picker.sh")
check "same-named user theme appears once (shadows built-in)" \
  "$(printf '%s\n' "$shadow_out" | cut -f1 | grep -cx 'builtin')" "1"
check "shadowed entry uses user theme wallpaper" \
  "$(printf '%s\n' "$shadow_out" | grep '^builtin	' | cut -f3)" \
  "$H/.config/hypr/user/themes/builtin/wallpaper.webp"
rm -rf "$H/.config/hypr/user/themes/builtin"

# Overriding only THEMES_DIR disables default USER_THEMES_DIR scanning.
ONLY_BUILTIN="$TMP/only-builtin"
mkdir -p "$ONLY_BUILTIN/solo"
iso_out=$(HOME="$H" THEMES_DIR="$ONLY_BUILTIN" bash "$H/.local/bin/hyprsimple-theme-picker.sh")
check "THEMES_DIR-only override ignores HOME user/themes" \
  "$(printf '%s\n' "$iso_out" | cut -f1)" "solo"

# Interactive mode prompts for theme name, wallpaper path (stripping quotes), and mode.
: >"$CALL_LOG"
printf "Interactive Sky\n'%s'\ndark\n" "$SRC/dusk.png" |
  CALL_LOG="$CALL_LOG" NOTIFY_LOG="$NOTIFY_LOG" HOME="$H" \
  PATH="$MATV3:$STUB:/usr/bin:/bin" \
  bash "$H/.local/bin/fajr-new-theme.sh" --interactive --no-apply >/dev/null 2>&1
check "--interactive creates theme from prompted input" "$?" "0"
check "--interactive strips quotes and writes palette.json" \
  "$(jq -r '.primary' "$H/.config/hypr/user/themes/interactive-sky/palette.json" 2>/dev/null)" "#aabbcc"
rm -rf "$H/.config/hypr/user/themes/interactive-sky"

# ---- 6. theme-switcher.sh & wallpaper-switcher.sh ----------------------------

GS_LOG="$TMP/gsettings.log"
cat >"$STUB/gsettings" <<'STUBEOF'
#!/bin/bash
printf '%s\n' "$*" >>"$GS_LOG"
exit 0
STUBEOF
chmod +x "$STUB/gsettings"

: >"$GS_LOG"
: >"$CALL_LOG"
GS_LOG="$GS_LOG" CALL_LOG="$CALL_LOG" NOTIFY_LOG="$NOTIFY_LOG" HOME="$H" \
  PATH="$STUB:/usr/bin:/bin" bash "$H/.local/bin/theme-switcher.sh" morning-light >/dev/null 2>&1
check "switching to light user theme exits 0" "$?" "0"
check "light user theme sets prefer-light" \
  "$(grep -c 'color-scheme prefer-light' "$GS_LOG")" "1"

: >"$GS_LOG"
GS_LOG="$GS_LOG" CALL_LOG="$CALL_LOG" NOTIFY_LOG="$NOTIFY_LOG" HOME="$H" \
  PATH="$STUB:/usr/bin:/bin" bash "$H/.local/bin/theme-switcher.sh" fajr-dawn-sky >/dev/null 2>&1
check "switching to dark user theme exits 0" "$?" "0"
check "dark user theme sets prefer-dark" \
  "$(grep -c 'color-scheme prefer-dark' "$GS_LOG")" "1"

: >"$CALL_LOG"
CALL_LOG="$CALL_LOG" NOTIFY_LOG="$NOTIFY_LOG" HOME="$H" \
  PATH="$STUB:/usr/bin:/bin" bash "$H/.local/bin/theme-switcher.sh" nonexistent >/dev/null 2>&1
check "missing theme exits 1" "$?" "1"
check "missing theme makes no transition calls" "$(grep -c '^qs ' "$CALL_LOG")" "0"

: >"$CALL_LOG"
CALL_LOG="$CALL_LOG" NOTIFY_LOG="$NOTIFY_LOG" HOME="$H" \
  PATH="$STUB:/usr/bin:/bin" bash "$H/.local/bin/wallpaper-switcher.sh" pick >/dev/null 2>&1
check "wallpaper-switcher.sh pick succeeds for user theme" "$?" "0"
check "wallpaper-switcher.sh pick toggles wallpapers panel" \
  "$(grep -c 'ipc call bar toggle wallpapers' "$CALL_LOG")" "1"

# ---- 7. hyprland.lua pcall safety --------------------------------------------

if command -v lua >/dev/null 2>&1; then
  LH="$TMP/lua-home"
  must_be_fixture "$LH"
  mkdir -p "$LH/.config/hypr/bindings" "$LH/install/default/hypr"
  for m in monitors looknfeel input windows autostart; do
    printf 'return {}\n' >"$LH/.config/hypr/$m.lua"
  done
  printf 'return {}\n' >"$LH/.config/hypr/bindings/applications.lua"
  printf 'return {}\n' >"$LH/install/default/hypr/hyprsimple.lua"

  run_lua_entry() {
    cat >"$TMP/run-entry.lua" <<LUAEOF
local starts = {}
local last_col = nil
hl = {
  on = function(_, fn) table.insert(starts, fn) end,
  exec_cmd = function(cmd) print("EXEC " .. cmd) end,
  config = function(t)
    if t and t.general and t.general.col then last_col = t.general.col end
  end,
  env = function() end,
  bind = function() end,
  gesture = function() end,
  device = function() end,
  dsp = setmetatable({}, { __index = function() return function() end end }),
}
local ok, err = pcall(dofile, "$REPO/.config/hypr/hyprland.lua")
print("OK=" .. tostring(ok))
if not ok then print("ERR=" .. tostring(err)) end
if last_col then
  print("ACTIVE=" .. tostring(last_col.active_border))
  print("INACTIVE=" .. tostring(last_col.inactive_border))
end
for _, fn in ipairs(starts) do fn() end
LUAEOF
    HOME="$LH" HYPRSIMPLE_PATH="$LH/install" lua "$TMP/run-entry.lua" 2>&1
  }

  # Valid pure-table theme.lua
  printf 'return { border_active = "#11aa22", border_inactive = "#334455" }\n' \
    >"$LH/.config/hypr/theme-active.lua"
  lo=$(run_lua_entry)
  check "pure-table theme.lua loads cleanly" "$(grep -c '^OK=true$' <<<"$lo")" "1"
  check "pure-table border colors applied" \
    "$(grep -c '^ACTIVE=rgb(11aa22)$' <<<"$lo")$(grep -c '^INACTIVE=rgb(334455)$' <<<"$lo")" "11"

  # Syntax error in theme-active.lua
  printf 'local broken = {\n' >"$LH/.config/hypr/theme-active.lua"
  lo=$(run_lua_entry)
  check "syntax-error theme.lua does not crash entrypoint" "$(grep -c '^OK=true$' <<<"$lo")" "1"
  check "syntax-error theme.lua notifies on start" "$(grep -c 'did not load' <<<"$lo")" "1"

  # Runtime error in theme-active.lua
  printf 'error("boom")\n' >"$LH/.config/hypr/theme-active.lua"
  lo=$(run_lua_entry)
  check "runtime-error theme.lua does not crash entrypoint" "$(grep -c '^OK=true$' <<<"$lo")" "1"
  check "runtime-error theme.lua notifies on start" "$(grep -c 'boom' <<<"$lo")" "1"

  # Dangling symlink
  rm -f "$LH/.config/hypr/theme-active.lua"
  ln -s "$LH/nonexistent/theme.lua" "$LH/.config/hypr/theme-active.lua"
  lo=$(run_lua_entry)
  check "dangling theme-active.lua symlink does not crash entrypoint" \
    "$(grep -c '^OK=true$' <<<"$lo")" "1"
else
  fail "lua is not installed, cannot verify hyprland.lua pcall safety"
fi

# ---- 8. migration 1797907845.sh ----------------------------------------------

MH="$TMP/mig-home"
MI="$TMP/mig-install"
must_be_fixture "$MH"
must_be_fixture "$MI"
mkdir -p "$MH/.config/hypr" "$MI/.config/hypr"
cp "$REPO/.config/hypr/hyprland.lua" "$MI/.config/hypr/hyprland.lua"
cp "$REPO/test/fixtures/hypr/hyprland.lua.pre-softload" "$MH/.config/hypr/hyprland.lua"

mout=$(HOME="$MH" HYPRSIMPLE_PATH="$MI" bash "$MIGRATION" 2>&1)
check "migration updates untouched shipped hyprland.lua" \
  "$(cmp -s "$MH/.config/hypr/hyprland.lua" "$MI/.config/hypr/hyprland.lua" && echo yes || echo no)" "yes"
check "migration reports the update" "$(grep -c 'Updated' <<<"$mout")" "1"
check "migration creates backup" \
  "$([[ -f $MH/.config/hypr/hyprland.lua.bak ]] && echo yes || echo no)" "yes"

mout2=$(HOME="$MH" HYPRSIMPLE_PATH="$MI" bash "$MIGRATION" 2>&1)
check "migration is idempotent on current file" "$(grep -c 'Updated' <<<"$mout2")" "0"

rm -f "$MH/.config/hypr/hyprland.lua.bak"
printf '%s\n' "-- custom user hyprland.lua" >"$MH/.config/hypr/hyprland.lua"
mout3=$(HOME="$MH" HYPRSIMPLE_PATH="$MI" bash "$MIGRATION" 2>&1)
check "migration leaves edited hyprland.lua alone" \
  "$(cat "$MH/.config/hypr/hyprland.lua")" "-- custom user hyprland.lua"
check "migration points edited users to hyprsimple-refresh-config.sh" \
  "$(grep -c 'hyprsimple-refresh-config.sh hypr/hyprland.lua' <<<"$mout3")" "1"

# ---- 9. Minimal Quickshell (removed theme-creator GUI + Command Palette) -----

check "NewThemeDialog.qml is deleted" \
  "$([[ ! -e $QML/panels/NewThemeDialog.qml ]] && echo gone || echo present)" "gone"
check "ThemeCreatorService.qml is deleted" \
  "$([[ ! -e $QML/system/ThemeCreatorService.qml ]] && echo gone || echo present)" "gone"

leftover_gui=0
for qml_file in \
  "$QML/panels/ImagePickerPanel.qml" \
  "$QML/bar/Bar.qml" \
  "$QML/panels/PopupPanel.qml" \
  "$QML/panels/OtherScreenCatcher.qml" \
  "$QML/shell.qml"; do
  hits=$(grep -cE 'NewThemeDialog|ThemeCreatorService|themeCreator|kdialog' "$qml_file" || true)
  leftover_gui=$((leftover_gui + hits))
done
check "no theme-creator GUI or kdialog references remain in core QML files" "$leftover_gui" "0"

# Command registry (fajr-commands.sh)
CMD_REG="$BIN/fajr-commands.sh"
cmd_help=$(bash "$CMD_REG" --help 2>&1)
check "fajr-commands.sh --help exits 0" "$?" "0"
check "fajr-commands.sh --help prints Usage line" \
  "$(grep -c '^Usage: fajr-commands\.sh ' <<<"$cmd_help")" "1"

reg_json=$(HOME="$H" bash "$CMD_REG" --json)
check "fajr-commands.sh --json exits 0" "$?" "0"
check "fajr-commands.sh emits valid JSON array matching required schema" \
  "$(jq -e 'type == "array" and length >= 4 and all(.[]; type == "object" and (.id | type == "string" and length > 0) and (.title | type == "string" and length > 0) and (.description | type == "string" and length > 0) and (.command | type == "string" and length > 0) and (.terminal | type == "boolean")) and (map(.id) | length) == (map(.id) | unique | length)' <<<"$reg_json" >/dev/null 2>&1 && echo ok || echo bad)" "ok"
check "registry lists core commands with expected terminal flags" \
  "$(jq -r '[.[] | select(.id == "fajr-new-theme" or .id == "theme-switcher" or .id == "wallpaper-picker" or .id == "fajr-update")] | sort_by(.id) | map(.id + ":" + (.terminal | tostring)) | join(",")' <<<"$reg_json")" \
  "fajr-new-theme:true,fajr-update:true,theme-switcher:false,wallpaper-picker:false"

reg_count=$(jq 'length' <<<"$reg_json")
list_count=$(HOME="$H" bash "$CMD_REG" --list | wc -l | tr -d ' ')
check "fajr-commands.sh --list line count matches --json array length" "$list_count" "$reg_count"

# Custom commands.json merge and invalid JSON resilience
USER_CMDS="$TMP/commands.json"
cat >"$USER_CMDS" <<'JSON'
[
  {
    "id": "fajr-update",
    "title": "Custom Update",
    "description": "Overridden update command",
    "command": "~/.local/bin/fajr-update.sh --branch main",
    "terminal": true
  },
  {
    "id": "hello-world",
    "title": "Hello World",
    "description": "User-defined command entry",
    "command": "echo hello",
    "terminal": true
  }
]
JSON
merged_json=$(HOME="$H" FAJR_COMMANDS_FILE="$USER_CMDS" bash "$CMD_REG" --json)
check "user commands.json overrides matching id and appends new id" \
  "$(jq -r '(.[] | select(.id == "fajr-update") | .title) + "|" + ((.[] | select(.id == "hello-world") | .id) // "missing") + "|" + (length | tostring)' <<<"$merged_json")" \
  "Custom Update|hello-world|$((reg_count + 1))"

printf '{not json\n' >"$USER_CMDS"
fallback_json=$(HOME="$H" FAJR_COMMANDS_FILE="$USER_CMDS" bash "$CMD_REG" --json 2>/dev/null)
check "invalid commands.json degrades gracefully to built-ins" \
  "$(jq 'length' <<<"$fallback_json")" "$reg_count"

# CommandPalette.qml syntax shape and wiring
PALETTE="$QML/panels/CommandPalette.qml"
check "CommandPalette.qml exists" "$([[ -f $PALETTE ]] && echo yes || echo no)" "yes"
check "CommandPalette.qml has balanced braces" \
  "$(awk '{ o += gsub(/\{/, "{"); c += gsub(/\}/, "}") } END { print (o > 0 && o == c) ? "balanced" : o ":" c }' "$PALETTE")" "balanced"
check "CommandPalette.qml imports Quickshell.Io and qs.theme" \
  "$(grep -c '^import Quickshell\.Io$' "$PALETTE")$(grep -c '^import qs\.theme$' "$PALETTE")" "11"
check "CommandPalette.qml filters by title, description, and command" \
  "$(filter_blk=$(sed -n '/filteredCommands:/,/^    }/p' "$PALETTE"); printf '%s%s%s' "$(grep -c 'entry\.title' <<<"$filter_blk")" "$(grep -c 'entry\.description' <<<"$filter_blk")" "$(grep -c 'entry\.command' <<<"$filter_blk")")" "111"
check "CommandPalette.qml handles Up, Down, Enter, and Escape keys" \
  "$(grep -q 'Qt\.Key_Up' "$PALETTE" && grep -q 'Qt\.Key_Down' "$PALETTE" && grep -q 'Qt\.Key_Return' "$PALETTE" && grep -q 'Qt\.Key_Enter' "$PALETTE" && grep -q 'Qt\.Key_Escape' "$PALETTE" && echo yes || echo no)" "yes"
check "CommandPalette.qml has no Timer or Image elements" \
  "$(grep -cE '\b(Timer|Image)[[:space:]]*\{' "$PALETTE")" "0"
check "CommandPalette.qml runs non-terminal commands via Process and terminal commands in a terminal" \
  "$(grep -q 'directRunner\.command = argv' "$PALETTE" && grep -q 'Quickshell\.execDetached(\[term, "-e"' "$PALETTE" && echo yes || echo no)" "yes"
check "CommandPalette.qml avoids Bar openPanel name property" \
  "$(grep -cE '^    (property string )?name: "[a-z]+"' "$PALETTE")" "0"
check "shell.qml instantiates CommandPalette" \
  "$(grep -c 'CommandPalette {' "$QML/shell.qml")" "1"
check "shell.qml exposes commandPalette IPC target with toggle()" \
  "$(grep -c 'target: "commandPalette"' "$QML/shell.qml")$(grep -c 'function toggle(): void' "$QML/shell.qml")" "11"
check "vars.lua defines commandPalette IPC command" \
  "$(grep -c '^M\.commandPalette = "qs -p " \.\. M\.bar \.\. " ipc call commandPalette toggle"$' "$REPO/default/hypr/vars.lua")" "1"
check "bindings/system.lua binds Command Palette with description" \
  "$(grep -c 'vars\.commandPalette.*description = "Command Palette"' "$REPO/default/hypr/bindings/system.lua")" "1"
check "extras theme catalog lists matugen and wallust" \
  "$(grep -cx 'matugen' "$REPO/extras/catalog/theme.list")$(grep -cx 'wallust' "$REPO/extras/catalog/theme.list")" "11"
check "bashrc.sh, zsh.sh, and fish.fish alias fajr-new-theme" \
  "$(grep -c '^alias fajr-new-theme=' "$BIN/bashrc.sh")$(grep -c '^alias fajr-new-theme=' "$BIN/zsh.sh")$(grep -c '^alias fajr-new-theme=' "$BIN/fish.fish")" "111"
check "bashrc.sh, zsh.sh, and fish.fish alias fajr-commands" \
  "$(grep -c '^alias fajr-commands=' "$BIN/bashrc.sh")$(grep -c '^alias fajr-commands=' "$BIN/zsh.sh")$(grep -c '^alias fajr-commands=' "$BIN/fish.fish")" "111"
check "hyprsimple-update.sh handles user/themes in both active-theme blocks" \
  "$(grep -c 'generated | hypr) active_theme_dir=' "$BIN/hyprsimple-update.sh")" "2"

# Verify Bar.qml currentCommand snippet resolves built-in, hypr, and user themes.
cc_cmd=$(sed -n 's/.*currentCommand: \["sh", "-c", '\''\(.*\)'\''\].*/\1/p' "$QML/bar/Bar.qml")
CH="$TMP/curr-home"
mkdir -p "$CH/.config/hypr/themes/alpha/generated" "$CH/.config/hypr/themes/gamma/hypr" "$CH/.config/hypr/user/themes/beta"
: >"$CH/.config/hypr/themes/alpha/generated/hyprland-colors.lua"
: >"$CH/.config/hypr/themes/gamma/hypr/colors.lua"
: >"$CH/.config/hypr/user/themes/beta/theme.lua"
ln -sfn "$CH/.config/hypr/themes/alpha/generated/hyprland-colors.lua" "$CH/.config/hypr/theme-active.lua"
check "Bar currentCommand resolves built-in generated theme" \
  "$(HOME="$CH" sh -c "$cc_cmd")" "alpha"
ln -sfn "$CH/.config/hypr/themes/gamma/hypr/colors.lua" "$CH/.config/hypr/theme-active.lua"
check "Bar currentCommand resolves built-in hypr colors theme" \
  "$(HOME="$CH" sh -c "$cc_cmd")" "gamma"
ln -sfn "$CH/.config/hypr/user/themes/beta/theme.lua" "$CH/.config/hypr/theme-active.lua"
check "Bar currentCommand resolves user theme" \
  "$(HOME="$CH" sh -c "$cc_cmd")" "beta"

if ((failures > 0)); then
  printf '\n%s check(s) failed\n' "$failures" >&2
  exit 1
fi
printf '\nall checks passed\n'
