#!/bin/bash
# Verifies migrations/1797864240.sh installs and configures Bibata-Modern-Ice
# as the default cursor on existing installs without touching the real HOME.

set -uo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MIGRATION="$REPO/migrations/1797864240.sh"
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

# Fake HYPRSIMPLE_PATH with a stubbed installer.sh that creates Bibata locally
# instead of hitting GitHub.
FAKE_REPO="$TMP/repo"
mkdir -p "$FAKE_REPO/extras/lib"
cat >"$FAKE_REPO/extras/lib/installer.sh" <<'EOF'
install_bibata_cursor() {
  mkdir -p "$HOME/.local/share/icons/Bibata-Modern-Ice/cursors"
  printf '[Icon Theme]\nName=Bibata-Modern-Ice\n' >"$HOME/.local/share/icons/Bibata-Modern-Ice/index.theme"
  return 0
}
EOF

FAKE_HOME="$TMP/home"
mkdir -p "$FAKE_HOME/.config/uwsm" "$FAKE_HOME/.config/hypr/themes/hyprsimple"
cat >"$FAKE_HOME/.config/uwsm/env" <<'EOF'
export XCURSOR_SIZE=24
export HYPRCURSOR_SIZE=24
EOF

HOME="$FAKE_HOME" HYPRSIMPLE_PATH="$FAKE_REPO" PATH="$STUB:/usr/bin:/bin" \
  bash "$MIGRATION" >"$TMP/out" 2>&1
rc=$?

check "migration exits 0 when Bibata is installed" "$rc" "0"
check "Bibata cursor directory exists under ~/.local/share/icons" \
  "$([[ -d $FAKE_HOME/.local/share/icons/Bibata-Modern-Ice/cursors ]] && echo yes || echo no)" "yes"
check "Bibata is symlinked under ~/.icons" \
  "$([[ -L $FAKE_HOME/.icons/Bibata-Modern-Ice ]] && echo yes || echo no)" "yes"
check "~/.icons/default/index.theme inherits Bibata-Modern-Ice" \
  "$(grep -c '^Inherits=Bibata-Modern-Ice$' "$FAKE_HOME/.icons/default/index.theme")" "1"
check "~/.local/share/icons/default/index.theme inherits Bibata-Modern-Ice" \
  "$(grep -c '^Inherits=Bibata-Modern-Ice$' "$FAKE_HOME/.local/share/icons/default/index.theme")" "1"
check "uwsm/env sets XCURSOR_THEME=Bibata-Modern-Ice" \
  "$(grep -c '^export XCURSOR_THEME=Bibata-Modern-Ice$' "$FAKE_HOME/.config/uwsm/env")" "1"
check "uwsm/env sets HYPRCURSOR_THEME=Bibata-Modern-Ice" \
  "$(grep -c '^export HYPRCURSOR_THEME=Bibata-Modern-Ice$' "$FAKE_HOME/.config/uwsm/env")" "1"
check "hyprsimple theme declares Bibata-Modern-Ice cursor" \
  "$(cat "$FAKE_HOME/.config/hypr/themes/hyprsimple/cursor-theme")" "Bibata-Modern-Ice"
check "gtk-3.0 settings.ini sets Bibata-Modern-Ice cursor" \
  "$(grep -c '^gtk-cursor-theme-name=Bibata-Modern-Ice$' "$FAKE_HOME/.config/gtk-3.0/settings.ini")" "1"
check "gtk-4.0 settings.ini sets Bibata-Modern-Ice cursor" \
  "$(grep -c '^gtk-cursor-theme-name=Bibata-Modern-Ice$' "$FAKE_HOME/.config/gtk-4.0/settings.ini")" "1"

# Re-running the migration when already configured exits 0 cleanly (idempotent)
HOME="$FAKE_HOME" HYPRSIMPLE_PATH="$FAKE_REPO" PATH="$STUB:/usr/bin:/bin" \
  bash "$MIGRATION" >"$TMP/out2" 2>&1
check "re-running migration is a clean no-op" "$?" "0"

if (( failures > 0 )); then
  printf '\n%d check(s) failed\n' "$failures" >&2
  exit 1
fi
printf '\nall checks passed\n'
