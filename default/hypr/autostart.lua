local vars = require("default.hypr.vars")

-- hyprsunset is not started here. It applies the profiles in
-- ~/.config/hypr/hyprsunset.conf and used to run as `uwsm app -- hyprsunset`,
-- a scope with no restart policy, and it does not survive a suspend: measured
-- across two cycles on one machine, started at login with hypridle and the
-- bar, and the only one of them gone afterwards, both times. Nothing
-- brought it back, so the profiles stopped applying for the rest of the
-- session.
--
-- It runs as hyprsunset.service now, the unit its own package ships, with a
-- hyprsimple drop-in raising Restart to always. install.sh enables it.

hl.on("hyprland.start", function()
  -- Slow-app-launch fix: import env into systemd + dbus before uwsm apps start
  -- so Quickshell and autostarted apps inherit XCURSOR/HYPRCURSOR settings.
  hl.exec_cmd([[sh -c 'systemctl --user import-environment $(env | cut -d= -f1)']])
  hl.exec_cmd("dbus-update-activation-environment --systemd --all")

  -- Ensure compositor and GTK cursor theme match the session default even
  -- after a fresh TTY install where D-Bus/Hyprland were not running yet.
  hl.exec_cmd([[sh -c 'theme="${HYPRCURSOR_THEME:-${XCURSOR_THEME:-Bibata-Modern-Ice}}"; size="${HYPRCURSOR_SIZE:-${XCURSOR_SIZE:-24}}"; for d in "$HOME/.local/share/icons" "$HOME/.icons" /usr/share/icons; do if [ -d "$d/$theme/cursors" ] || [ -f "$d/$theme/manifest.hl" ]; then hyprctl setcursor "$theme" "$size" >/dev/null 2>&1; gsettings set org.gnome.desktop.interface cursor-theme "$theme" >/dev/null 2>&1; gsettings set org.gnome.desktop.interface cursor-size "$size" >/dev/null 2>&1; break; fi; done']])

  local function quote(value) return "'" .. value:gsub("'", "'\\''") .. "'" end
  local imports = vars.bar .. (os.getenv("QML_IMPORT_PATH") and (":" .. os.getenv("QML_IMPORT_PATH")) or "")
  hl.exec_cmd("env " .. quote("QML_IMPORT_PATH=" .. imports) .. " uwsm app -- qs -p " .. quote(vars.bar))
  hl.exec_cmd("uwsm app -- wl-paste --type text --watch cliphist store")
  hl.exec_cmd("uwsm app -- wl-paste --type image --watch cliphist store")
  hl.exec_cmd("uwsm app -- hypridle")
  hl.exec_cmd("uwsm app -- " .. os.getenv("HOME") .. "/.local/bin/capslock-notify.sh")
  hl.exec_cmd("uwsm app -- " .. vars.terminal)
  -- apply, not on: the flag records what you chose, and login restores it
  -- rather than overriding it.
  hl.exec_cmd(os.getenv("HOME") .. "/.local/bin/toggle-live-wallpaper.sh apply")
end)

-- Mirror the laptop screen onto an external display as soon as one appears,
-- so plugging into a projector shows the same picture without a keypress.
-- SUPER + SHIFT + M switches to extended afterwards.
--
-- toggle-monitor-mirror.sh has documented this handler as its caller since the
-- day its on|off|quiet modes were added, and the handler was never written, so
-- those modes had no caller at all and a hotplug did nothing.
--
-- The event's payload is not read. The script asks hyprctl which monitors are
-- there, which is one source of truth rather than two, and it exits quietly
-- when there is no external display. That matters because this also fires for
-- the built-in panel at startup.
local mirror_script = os.getenv("HOME") .. "/.local/bin/toggle-monitor-mirror.sh"

hl.on("monitor.added", function()
  hl.exec_cmd(mirror_script .. " on quiet")
end)

-- A mirror set through hyprctl eval is a runtime setting, and a reload re-runs
-- monitors.lua, whose hl.monitor call covers every output, so the mirror was
-- lost. theme-switcher.sh reloads on every theme switch, which meant changing
-- theme un-mirrored a projector in the middle of a presentation and said
-- nothing about it.
--
-- restore re-applies it only when it was asked for, so this is a no-op on the
-- ordinary reload. It runs here rather than from a require in the config,
-- because the config applies monitors.lua after hyprsimple's own modules and
-- would overwrite anything set earlier.
hl.on("config.reloaded", function()
  hl.exec_cmd(mirror_script .. " restore")
end)

-- And when the external display goes, the request to mirror it goes with it.
-- Otherwise the next reload would try to mirror onto a monitor that is not
-- there. This is the one hotplug case omarchy handles, in its
-- omarchy-hyprland-monitor-watch.
hl.on("monitor.removed", function()
  hl.exec_cmd(mirror_script .. " recover")
end)
