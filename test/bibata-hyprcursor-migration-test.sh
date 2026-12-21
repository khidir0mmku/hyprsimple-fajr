#!/bin/bash
# Verifies migrations/1797868307.sh upgrades an existing XCursor-only install
# to include Bibata-Modern-Ice Hyprcursor assets (manifest.hl + hyprcursors/)
# and enforces Bibata-Modern-Ice across uwsm/env, GTK, and icon defaults.

set -uo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MIGRATION="$REPO/migrations/1797868307.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "${TMP:?}"' EXIT

failures=0
pass() { printf 'ok - %s\n' "$1"; }
check() {
  if [[ $2 == "$3" ]]; then pass "$1"
  else printf 'not ok - %s (want %s, got %s)\n' "$1" "$3" "$2" >&2; failures=$((failures + 1)); fi
}

STUB="$TMP/stub"
mkdir -p "$STUB"
printf '#!/bin/bash\nexit 0\n' >"$STUB/gsettings"
printf '#!/bin/bash\nexit 0\n' >"$STUB/hyprctl"
printf '#!/bin/bash\nexit 1\n' >"$STUB/pgrep"
chmod +x "$STUB/gsettings" "$STUB/hyprctl" "$STUB/pgrep"

# Fake HYPRSIMPLE_PATH with a stubbed installer.sh that populates both XCursor
# and Hyprcursor layouts without touching the network.
FAKE_REPO="$TMP/repo"
mkdir -p "$FAKE_REPO/extras/lib"
cat >"$FAKE_REPO/extras/lib/installer.sh" <<'EOF'
install_bibata_cursor() {
  local dir="$HOME/.local/share/icons/Bibata-Modern-Ice"
  mkdir -p "$dir/cursors" "$dir/hyprcursors"
  printf '[Icon Theme]\nName=Bibata-Modern-Ice\n' >"$dir/index.theme"
  printf 'name = Bibata-Modern-Ice\ncursors_directory = hyprcursors\n' >"$dir/manifest.hl"
  return 0
}
EOF

# Simulate an existing install that already had XCursor-only Bibata (from
# 1797864240.sh) and catppuccin/rosepine still pointing at Adwaita.
FAKE_HOME="$TMP/home"
mkdir -p "$FAKE_HOME/.config/uwsm" \
  "$FAKE_HOME/.config/hypr/themes/hyprsimple" \
  "$FAKE_HOME/.config/hypr/themes/catppuccin" \
  "$FAKE_HOME/.config/hypr/themes/rosepine" \
  "$FAKE_HOME/.local/share/icons/Bibata-Modern-Ice/cursors" \
  "$FAKE_HOME/.icons/default" \
  "$FAKE_HOME/.local/share/icons/default"

printf '[Icon Theme]\nInherits=Bibata-Modern-Ice\n' >"$FAKE_HOME/.icons/default/index.theme"
printf '[Icon Theme]\nInherits=Bibata-Modern-Ice\n' >"$FAKE_HOME/.local/share/icons/default/index.theme"
printf 'Adwaita\n' >"$FAKE_HOME/.config/hypr/themes/catppuccin/cursor-theme"
printf 'Adwaita\n' >"$FAKE_HOME/.config/hypr/themes/rosepine/cursor-theme"
cat >"$FAKE_HOME/.config/uwsm/env" <<'EOF'
export XCURSOR_THEME=Bibata-Modern-Ice
export HYPRCURSOR_THEME=Bibata-Modern-Ice
EOF

HOME="$FAKE_HOME" HYPRSIMPLE_PATH="$FAKE_REPO" PATH="$STUB:/usr/bin:/bin" \
  bash "$MIGRATION" >"$TMP/out" 2>&1
rc=$?

check "migration exits 0 when upgrading XCursor-only install" "$rc" "0"
check "manifest.hl exists under ~/.local/share/icons/Bibata-Modern-Ice" \
  "$([[ -f $FAKE_HOME/.local/share/icons/Bibata-Modern-Ice/manifest.hl ]] && echo yes || echo no)" "yes"
check "hyprcursors directory exists under ~/.local/share/icons/Bibata-Modern-Ice" \
  "$([[ -d $FAKE_HOME/.local/share/icons/Bibata-Modern-Ice/hyprcursors ]] && echo yes || echo no)" "yes"
check "Bibata is symlinked under ~/.icons" \
  "$([[ -L $FAKE_HOME/.icons/Bibata-Modern-Ice ]] && echo yes || echo no)" "yes"
check "uwsm/env sets XCURSOR_SIZE=24" \
  "$(grep -c '^export XCURSOR_SIZE=24$' "$FAKE_HOME/.config/uwsm/env")" "1"
check "uwsm/env sets HYPRCURSOR_SIZE=24" \
  "$(grep -c '^export HYPRCURSOR_SIZE=24$' "$FAKE_HOME/.config/uwsm/env")" "1"
check "catppuccin cursor-theme updated to Bibata-Modern-Ice" \
  "$(cat "$FAKE_HOME/.config/hypr/themes/catppuccin/cursor-theme")" "Bibata-Modern-Ice"
check "rosepine cursor-theme updated to Bibata-Modern-Ice" \
  "$(cat "$FAKE_HOME/.config/hypr/themes/rosepine/cursor-theme")" "Bibata-Modern-Ice"
check "gtk-3.0 settings.ini sets Bibata-Modern-Ice cursor" \
  "$(grep -c '^gtk-cursor-theme-name=Bibata-Modern-Ice$' "$FAKE_HOME/.config/gtk-3.0/settings.ini")" "1"
check "gtk-4.0 settings.ini sets Bibata-Modern-Ice cursor" \
  "$(grep -c '^gtk-cursor-theme-name=Bibata-Modern-Ice$' "$FAKE_HOME/.config/gtk-4.0/settings.ini")" "1"

# Re-running when both XCursor and Hyprcursor are present is a clean no-op
HOME="$FAKE_HOME" HYPRSIMPLE_PATH="$FAKE_REPO" PATH="$STUB:/usr/bin:/bin" \
  bash "$MIGRATION" >"$TMP/out2" 2>&1
check "re-running migration is a clean no-op" "$?" "0"

if (( failures > 0 )); then
  printf '\n%d check(s) failed\n' "$failures" >&2
  exit 1
fi
printf '\nall checks passed\n'
