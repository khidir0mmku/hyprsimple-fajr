pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// User settings persisted as JSON (~/.config/quickshell/settings.json).
// FileView watches the file so external edits or Process writes update the shell immediately.
Singleton {
    id: root

    readonly property string path: Quickshell.env("QS_SETTINGS_FILE")
        || Quickshell.env("HOME") + "/.config/quickshell/settings.json"

    readonly property var defaults: ({
        bar: {
            position: "top",
            height: 36,
            showWorkspaces: true,
            showClock: true,
            clockFormat24h: true,
            showSystemStats: true
        },
        wallpaper: {
            path: "",
            liveCycle: false
        }
    })

    // Parsed JSON object; empty until loaded from disk.
    property var data: ({})
    property bool loaded: false
    property bool saving: saveProcess.running
    property bool reloading: reloadProcess.running

    signal saved(bool ok)
    signal hyprlandReloaded(bool ok)

    // Reactive Bar settings
    readonly property string barPosition: (data.bar?.position === "bottom") ? "bottom" : "top"
    readonly property int barHeight: {
        const raw = Number(data.bar?.height)
        return Number.isFinite(raw) ? Math.max(28, Math.min(48, Math.round(raw))) : defaults.bar.height
    }
    readonly property bool showWorkspaces: data.bar?.showWorkspaces !== false
    readonly property bool showClock: data.bar?.showClock !== false
    readonly property bool clockFormat24h: data.bar?.clockFormat24h !== false
    readonly property bool showSystemStats: data.bar?.showSystemStats !== false

    // Reactive Wallpaper settings
    readonly property string wallpaperPath: typeof data.wallpaper?.path === "string" ? data.wallpaper.path : ""
    readonly property bool liveWallpaper: data.wallpaper?.liveCycle === true

    // Pending reload flag triggered after saveProcess completes.
    property bool _reloadAfterSave: false

    function normalized(input) {
        const barIn = input?.bar ?? {}
        const wpIn = input?.wallpaper ?? {}
        const rawHeight = Number(barIn.height)
        const height = Number.isFinite(rawHeight)
            ? Math.max(28, Math.min(48, Math.round(rawHeight)))
            : defaults.bar.height

        return {
            bar: {
                position: barIn.position === "bottom" ? "bottom" : "top",
                height: height,
                showWorkspaces: barIn.showWorkspaces !== false,
                showClock: barIn.showClock !== false,
                clockFormat24h: barIn.clockFormat24h !== false,
                showSystemStats: barIn.showSystemStats !== false
            },
            wallpaper: {
                path: typeof wpIn.path === "string" ? wpIn.path.trim() : "",
                liveCycle: wpIn.liveCycle === true
            }
        }
    }

    // Writes the settings JSON via Process (in-place so FileView receives the change)
    // and optionally reloads Hyprland once written.
    function save(nextSettings, shouldReloadHyprland) {
        const clean = normalized(nextSettings)
        const prevWallpaper = root.wallpaperPath
        const prevLive = root.liveWallpaper

        _reloadAfterSave = shouldReloadHyprland === true

        saveProcess.command = [
            "sh", "-c",
            'mkdir -p "$(dirname "$1")" && printf "%s\\n" "$2" > "$1"',
            "sh",
            root.path,
            JSON.stringify(clean, null, 2)
        ]
        saveProcess.running = true

        // Apply wallpaper changes through HyprSimple's scripts when modified.
        if (clean.wallpaper.path !== "" && clean.wallpaper.path !== prevWallpaper) {
            applyWallpaper(clean.wallpaper.path)
        }
        if (clean.wallpaper.liveCycle !== prevLive) {
            applyLiveWallpaper(clean.wallpaper.liveCycle)
        }
    }

    function reset(shouldReloadHyprland) {
        save(defaults, shouldReloadHyprland)
    }

    function reloadHyprland() {
        reloadProcess.running = true
    }

    function applyWallpaper(filePath) {
        if (!filePath || filePath.trim() === "") return
        wallpaperApplyProcess.command = [
            Quickshell.env("HOME") + "/.local/bin/wallpaper-switcher.sh",
            "apply",
            filePath.trim()
        ]
        wallpaperApplyProcess.running = true
    }

    function applyLiveWallpaper(enabled) {
        liveWallpaperProcess.command = [
            Quickshell.env("HOME") + "/.local/bin/toggle-live-wallpaper.sh",
            enabled ? "on" : "off"
        ]
        liveWallpaperProcess.running = true
    }

    FileView {
        id: settingsFile
        path: root.path
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: {
            if (Object.keys(root.data).length > 0) root.data = ({})
            retry.start()
        }
        onLoaded: {
            try {
                root.data = JSON.parse(text())
                root.loaded = true
                console.log("settings: loaded", path)
            } catch (e) {
                console.log("settings: ignoring unreadable", path, e.message)
            }
        }
    }

    // A file that does not exist yet cannot be watched; check periodically until created.
    Timer {
        id: retry
        interval: 3000
        onTriggered: settingsFile.reload()
    }

    Process {
        id: saveProcess
        onExited: exitCode => {
            const ok = exitCode === 0
            if (ok) {
                retry.stop()
                settingsFile.reload()
            }
            root.saved(ok)
            if (ok && root._reloadAfterSave) {
                root._reloadAfterSave = false
                root.reloadHyprland()
            } else {
                root._reloadAfterSave = false
            }
        }
    }

    Process {
        id: reloadProcess
        command: ["hyprctl", "reload"]
        onExited: exitCode => root.hyprlandReloaded(exitCode === 0)
    }

    Process {
        id: wallpaperApplyProcess
    }

    Process {
        id: liveWallpaperProcess
    }
}
