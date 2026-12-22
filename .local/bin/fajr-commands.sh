#!/bin/bash
# Central registry of HyprSimple Fajr CLI commands for the Quickshell Command
# Palette and terminal tooling. Merges optional user overrides/additions from
# ~/.config/quickshell/commands.json (or $FAJR_COMMANDS_FILE) when present.

set -uo pipefail

usage() {
  echo "Usage: fajr-commands.sh [--json|--list]"
}

FORMAT="json"
while (($# > 0)); do
  case "$1" in
    -h | --help)
      usage
      exit 0
      ;;
    --json)
      FORMAT="json"
      shift
      ;;
    --list)
      FORMAT="list"
      shift
      ;;
    *)
      echo "fajr-commands: unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

builtin_commands_json() {
  cat <<'JSON'
[
  {
    "id": "fajr-new-theme",
    "title": "New Theme from Wallpaper",
    "description": "Generate and apply a user theme from a wallpaper image",
    "command": "~/.local/bin/fajr-new-theme.sh --interactive",
    "terminal": true
  },
  {
    "id": "theme-switcher",
    "title": "Switch Theme",
    "description": "Open the theme picker to switch active color themes",
    "command": "~/.local/bin/theme-switcher.sh",
    "terminal": false
  },
  {
    "id": "wallpaper-picker",
    "title": "Pick Wallpaper",
    "description": "Open the wallpaper picker for the active theme",
    "command": "~/.local/bin/wallpaper-switcher.sh pick",
    "terminal": false
  },
  {
    "id": "wallpaper-next",
    "title": "Next Wallpaper",
    "description": "Cycle to the next wallpaper in the active theme",
    "command": "~/.local/bin/wallpaper-switcher.sh next",
    "terminal": false
  },
  {
    "id": "wallpaper-add",
    "title": "Add Wallpapers",
    "description": "Copy image files into the active theme backgrounds",
    "command": "~/.local/bin/wallpaper-switcher.sh add",
    "terminal": false
  },
  {
    "id": "toggle-live-wallpaper",
    "title": "Toggle Live Wallpaper",
    "description": "Toggle automatic wallpaper cycling every 30 seconds",
    "command": "~/.local/bin/toggle-live-wallpaper.sh",
    "terminal": false
  },
  {
    "id": "fajr-update",
    "title": "Update HyprSimple Fajr",
    "description": "Pull updates, install packages, and run migrations",
    "command": "~/.local/bin/fajr-update.sh",
    "terminal": true
  },
  {
    "id": "fajr-extras-list",
    "title": "Fajr Extras Catalog",
    "description": "List optional Fajr Extras packages and install status",
    "command": "~/.local/share/hyprsimple/bin/fajr-extras list",
    "terminal": true
  },
  {
    "id": "fajr-plugin-list",
    "title": "List Plugins",
    "description": "Show installed Quickshell plugins and their status",
    "command": "~/.local/bin/fajr-plugin list",
    "terminal": true
  },
  {
    "id": "fajr-debug",
    "title": "Diagnostic Report",
    "description": "Collect HyprSimple Fajr system and session debug info",
    "command": "~/.local/bin/fajr-debug.sh",
    "terminal": true
  },
  {
    "id": "toggle-nightlight",
    "title": "Toggle Nightlight",
    "description": "Switch screen color temperature between warm and daylight",
    "command": "~/.local/bin/toggle-nightlight.sh",
    "terminal": false
  },
  {
    "id": "toggle-idle",
    "title": "Toggle Keep Awake",
    "description": "Pause or resume idle lock and screen sleep",
    "command": "~/.local/bin/toggle-idle.sh",
    "terminal": false
  },
  {
    "id": "toggle-bluetooth",
    "title": "Toggle Bluetooth",
    "description": "Power the default Bluetooth controller on or off",
    "command": "~/.local/bin/toggle-bluetooth.sh",
    "terminal": false
  },
  {
    "id": "audio-switch",
    "title": "Switch Audio Output",
    "description": "Cycle to the next available audio output device",
    "command": "~/.local/bin/audio-switch.sh",
    "terminal": false
  },
  {
    "id": "screenshot-smart",
    "title": "Take Screenshot",
    "description": "Select a region, window, or screen to save and copy",
    "command": "~/.local/bin/screenshot.sh smart",
    "terminal": false
  },
  {
    "id": "screen-record",
    "title": "Record Screen",
    "description": "Open the screen recording controls",
    "command": "~/.local/bin/hyprsimple-record-menu.sh",
    "terminal": false
  },
  {
    "id": "clipboard-history",
    "title": "Clipboard History",
    "description": "Browse and copy entries from clipboard history",
    "command": "~/.local/bin/hyprsimple-clipboard-menu.sh",
    "terminal": false
  },
  {
    "id": "show-keybindings",
    "title": "Show Keybindings",
    "description": "View active Hyprland keyboard shortcuts",
    "command": "~/.local/bin/show-keybindings.sh",
    "terminal": false
  },
  {
    "id": "wifi-scan",
    "title": "Scan Wi-Fi Networks",
    "description": "Rescan and list nearby wireless networks",
    "command": "~/.local/bin/wifi.sh",
    "terminal": true
  },
  {
    "id": "setup-dns",
    "title": "Configure DNS",
    "description": "Interactively configure system DNS servers",
    "command": "~/.local/bin/setup-dns.sh",
    "terminal": true
  },
  {
    "id": "restart-bar",
    "title": "Restart Bar",
    "description": "Restart the Quickshell status bar",
    "command": "setsid -f ~/.local/bin/hyprsimple-restart-bar.sh",
    "terminal": false
  }
]
JSON
}

USER_COMMANDS_FILE="${FAJR_COMMANDS_FILE:-${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/commands.json}"

load_commands_json() {
  local builtins
  builtins=$(builtin_commands_json)

  if [[ -f $USER_COMMANDS_FILE ]]; then
    if ! command -v jq >/dev/null 2>&1; then
      echo "fajr-commands: jq not found, ignoring $USER_COMMANDS_FILE" >&2
      printf '%s\n' "$builtins"
      return 0
    fi

    if jq -e '
      type == "array" and all(.[];
        type == "object" and
        (.id | type == "string" and length > 0) and
        (.title | type == "string" and length > 0) and
        (.description | type == "string" and length > 0) and
        (.command | type == "string" and length > 0) and
        (.terminal | type == "boolean")
      )
    ' "$USER_COMMANDS_FILE" >/dev/null 2>&1; then
      jq -n --argjson base "$builtins" --slurpfile user_arr "$USER_COMMANDS_FILE" '
        ($user_arr[0]) as $user |
        ($user | map({key: .id, value: .}) | from_entries) as $overrides |
        ($base | map(.id)) as $base_ids |
        ($base | map($overrides[.id] // .)) +
        ($user | map(select((.id as $id | $base_ids | index($id)) == null)))
      '
      return 0
    fi

    echo "fajr-commands: ignoring invalid command registry: $USER_COMMANDS_FILE" >&2
  fi

  printf '%s\n' "$builtins"
}

OUTPUT_JSON=$(load_commands_json)

if [[ $FORMAT == "list" ]]; then
  if ! command -v jq >/dev/null 2>&1; then
    echo "fajr-commands: --list requires jq" >&2
    exit 1
  fi
  jq -r '.[] | [.id, .title, .description, .command] | @tsv' <<<"$OUTPUT_JSON"
else
  printf '%s\n' "$OUTPUT_JSON"
fi
