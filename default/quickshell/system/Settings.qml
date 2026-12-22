pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// User settings persisted as JSON (~/.config/quickshell/settings.json).
// FileView watches the file so external edits or Process writes update the shell immediately.
// Keep this singleton free of qs.* imports to avoid module cycles via Hyprsimple/qmldir.
Singleton {
    id: root

    readonly property string path: Quickshell.env("QS_SETTINGS_FILE")
        || Quickshell.env("HOME") + "/.config/quickshell/settings.json"

    readonly property var barWidgets: [
        // Default on-bar widgets (12)
        { id: "workspaces", label: "Workspaces", description: "Hyprland workspace switcher", icon: "grid_view", defaultZone: "left" },
        { id: "clock", label: "Clock", description: "Date, time, and calendar popup", icon: "calendar_month", defaultZone: "center" },
        { id: "system", label: "System Monitor", description: "Memory usage & system panel", icon: "memory_alt", defaultZone: "right" },
        { id: "mic", label: "Microphone", description: "Input volume & mute toggle", icon: "mic", defaultZone: "right" },
        { id: "volume", label: "Volume", description: "Output volume & audio device", icon: "volume_up", defaultZone: "right" },
        { id: "network", label: "Network", description: "Wi-Fi & Ethernet status", icon: "network_wifi", defaultZone: "right" },
        { id: "bluetooth", label: "Bluetooth", description: "Bluetooth devices & battery", icon: "bluetooth", defaultZone: "right" },
        { id: "notifications", label: "Notifications", description: "Unread count & notification history", icon: "notifications", defaultZone: "right" },
        { id: "awake", label: "Keep Awake", description: "Prevent idle lock & sleep", icon: "coffee", defaultZone: "right" },
        { id: "battery", label: "Battery", description: "Laptop battery status", icon: "battery_full", defaultZone: "right" },
        { id: "settings", label: "Settings", description: "Open settings drawer (Super + ,)", icon: "settings", defaultZone: "right" },
        { id: "power", label: "Power Menu", description: "Lock, suspend, logout & power", icon: "power_settings_new", defaultZone: "right" },
        // Optional add-on widgets (8)
        { id: "launcher", label: "App Launcher", description: "Open the application drawer", icon: "apps", defaultZone: "left" },
        { id: "activeWindow", label: "Active Window", description: "Focused Hyprland window title", icon: "web_asset", defaultZone: "left" },
        { id: "cpu", label: "CPU Usage", description: "Live CPU usage indicator", icon: "memory", defaultZone: "right" },
        { id: "themes", label: "Theme Picker", description: "Switch HyprSimple color themes", icon: "palette", defaultZone: "right" },
        { id: "wallpapers", label: "Wallpaper Picker", description: "Pick or manage wallpapers", icon: "wallpaper", defaultZone: "right" },
        { id: "clipboard", label: "Clipboard", description: "Browse clipboard history", icon: "content_paste", defaultZone: "right" },
        { id: "record", label: "Screen Record", description: "Start or manage screen recording", icon: "radio_button_checked", defaultZone: "left" },
        { id: "keybinds", label: "Keybindings", description: "Show Hyprland keybindings", icon: "keyboard", defaultZone: "right" }
    ]

    readonly property var spacerTypes: [
        { id: "spacer", isSpacer: true, spacerKind: "fixed", label: "Fixed Spacer", description: "Fixed gap between icons (12–72 px)", icon: "space_bar", defaultZone: "left" },
        { id: "flex", isSpacer: true, spacerKind: "flex", label: "Expanding Spacer", description: "Fills available empty space on the bar", icon: "open_in_full", defaultZone: "left" }
    ]

    readonly property var fixedSpacerSizes: [12, 24, 36, 48, 72]

    readonly property var defaultBarLayout: ({
        left: ["workspaces"],
        center: ["clock"],
        right: ["system", "mic", "volume", "network", "bluetooth", "notifications", "awake", "battery", "settings", "power"]
    })

    readonly property var defaults: ({
        bar: {
            position: "top",
            height: 36,
            clockFormat24h: true,
            layout: {
                left: ["workspaces"],
                center: ["clock"],
                right: ["system", "mic", "volume", "network", "bluetooth", "notifications", "awake", "battery", "settings", "power"]
            }
        },
        wallpaper: {
            path: "",
            liveCycle: false
        }
    })

    // Transient Edit Bar runtime state (not persisted to settings.json).
    property bool editMode: false
    property string editScreenName: ""

    function startEditBar(screenName) {
        editScreenName = screenName || ""
        editMode = true
    }

    function stopEditBar() {
        editMode = false
    }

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
        return Number.isFinite(raw) ? Math.max(28, Math.min(48, Math.round(raw))) : 36
    }
    readonly property bool clockFormat24h: data.bar?.clockFormat24h !== false
    readonly property var barLayout: sanitizeLayout(data.bar?.layout, data.bar)

    // Compatibility booleans derived from active bar layout.
    readonly property bool showWorkspaces: hasWidget("workspaces")
    readonly property bool showClock: hasWidget("clock")
    readonly property bool showSystemStats: hasWidget("system")

    // Reactive Wallpaper settings
    readonly property string wallpaperPath: typeof data.wallpaper?.path === "string" ? data.wallpaper.path : ""
    readonly property bool liveWallpaper: data.wallpaper?.liveCycle === true

    // Queued write state so rapid bar edits never race or get dropped.
    property var _pendingPayload: null
    property bool _pendingReloadAfterSave: false
    property bool _reloadAfterSave: false

    function isFixedSpacer(widgetId) {
        return typeof widgetId === "string" && (widgetId === "spacer" || widgetId.startsWith("spacer:"))
    }

    function isFlexSpacer(widgetId) {
        return typeof widgetId === "string" && (widgetId === "flex" || widgetId === "spacer-flex" || widgetId.startsWith("flex:"))
    }

    function isSpacer(widgetId) {
        return isFixedSpacer(widgetId) || isFlexSpacer(widgetId)
    }

    function spacerWidth(widgetId) {
        if (typeof widgetId !== "string" || !widgetId.startsWith("spacer:")) return 24
        const parts = widgetId.split(":")
        const raw = Number(parts[1])
        if (!Number.isFinite(raw)) return 24
        return Math.max(8, Math.min(160, Math.round(raw)))
    }

    function _spacerUid(widgetId) {
        if (typeof widgetId !== "string") return NaN
        const parts = widgetId.split(":")
        if (isFixedSpacer(widgetId) && parts.length >= 3) {
            const n = Number(parts[2])
            return Number.isInteger(n) && n > 0 ? n : NaN
        }
        if (isFlexSpacer(widgetId) && parts.length >= 2) {
            const n = Number(parts[1])
            return Number.isInteger(n) && n > 0 ? n : NaN
        }
        return NaN
    }

    function _nextSpacerId(layout, kind, widthPx) {
        let maxUid = 0
        for (const z of ["left", "center", "right"]) {
            const list = Array.isArray(layout?.[z]) ? layout[z] : []
            for (const id of list) {
                const uid = _spacerUid(id)
                if (Number.isInteger(uid) && uid > maxUid) maxUid = uid
            }
        }
        if (kind === "flex") return "flex:" + (maxUid + 1)
        const raw = Number(widthPx)
        const clamped = Number.isFinite(raw) ? Math.max(8, Math.min(160, Math.round(raw))) : 24
        return "spacer:" + clamped + ":" + (maxUid + 1)
    }

    function widgetMeta(widgetId) {
        if (isFixedSpacer(widgetId)) {
            const w = spacerWidth(widgetId)
            return {
                id: widgetId,
                isSpacer: true,
                spacerKind: "fixed",
                width: w,
                label: "Spacer (" + w + "px)",
                description: "Fixed width gap — click size to adjust",
                icon: "space_bar",
                defaultZone: "left"
            }
        }
        if (isFlexSpacer(widgetId)) {
            return {
                id: widgetId,
                isSpacer: true,
                spacerKind: "flex",
                label: "Expanding Spacer",
                description: "Stretches to fill empty bar space",
                icon: "open_in_full",
                defaultZone: "left"
            }
        }
        return barWidgets.find(w => w.id === widgetId) ?? null
    }

    function widgetZone(widgetId) {
        const layout = barLayout
        if (!layout) return ""
        for (const z of ["left", "center", "right"]) {
            if ((layout[z] ?? []).includes(widgetId)) return z
        }
        return ""
    }

    function hasWidget(widgetId) {
        return widgetZone(widgetId) !== ""
    }

    function sanitizeLayout(rawLayout, legacyBar) {
        if (!Array.isArray(root.barWidgets) || !root.defaultBarLayout) {
            return {
                left: ["workspaces"],
                center: ["clock"],
                right: ["system", "mic", "volume", "network", "bluetooth", "notifications", "awake", "battery", "settings", "power"]
            }
        }
        const known = {}
        for (const w of barWidgets) known[w.id] = true

        const hasExplicit = rawLayout && (
            Array.isArray(rawLayout.left)
            || Array.isArray(rawLayout.center)
            || Array.isArray(rawLayout.right)
        )

        const seen = {}
        const usedUids = {}
        const result = { left: [], center: [], right: [] }
        const zones = ["left", "center", "right"]

        if (hasExplicit) {
            let maxUid = 0
            for (const zone of zones) {
                const list = Array.isArray(rawLayout[zone]) ? rawLayout[zone] : []
                for (const id of list) {
                    const uid = _spacerUid(id)
                    if (Number.isInteger(uid) && uid > maxUid) maxUid = uid
                }
            }
            for (const zone of zones) {
                const list = Array.isArray(rawLayout[zone]) ? rawLayout[zone] : []
                for (const id of list) {
                    if (typeof id !== "string") continue
                    if (isFixedSpacer(id)) {
                        const w = spacerWidth(id)
                        let uid = _spacerUid(id)
                        if (!Number.isInteger(uid) || usedUids[uid]) uid = ++maxUid
                        usedUids[uid] = true
                        const normId = "spacer:" + w + ":" + uid
                        seen[normId] = true
                        result[zone].push(normId)
                    } else if (isFlexSpacer(id)) {
                        let uid = _spacerUid(id)
                        if (!Number.isInteger(uid) || usedUids[uid]) uid = ++maxUid
                        usedUids[uid] = true
                        const normId = "flex:" + uid
                        seen[normId] = true
                        result[zone].push(normId)
                    } else if (known[id] && !seen[id]) {
                        seen[id] = true
                        result[zone].push(id)
                    }
                }
            }
            return result
        }

        // Legacy fallback when layout is absent (fresh install or older settings.json).
        for (const zone of zones) {
            for (const id of defaultBarLayout[zone]) {
                if (id === "workspaces" && legacyBar?.showWorkspaces === false) continue
                if (id === "clock" && legacyBar?.showClock === false) continue
                if (id === "system" && legacyBar?.showSystemStats === false) continue
                if (seen[id]) continue
                seen[id] = true
                result[zone].push(id)
            }
        }
        return result
    }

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
                clockFormat24h: barIn.clockFormat24h !== false,
                layout: sanitizeLayout(barIn.layout, barIn)
            },
            wallpaper: {
                path: typeof wpIn.path === "string" ? wpIn.path.trim() : "",
                liveCycle: wpIn.liveCycle === true
            }
        }
    }

    function snapshot() {
        const layout = barLayout
        return {
            bar: {
                position: barPosition,
                height: barHeight,
                clockFormat24h: clockFormat24h,
                layout: {
                    left: [...layout.left],
                    center: [...layout.center],
                    right: [...layout.right]
                }
            },
            wallpaper: {
                path: wallpaperPath,
                liveCycle: liveWallpaper
            }
        }
    }

    function _validZone(zone) {
        return zone === "left" || zone === "center" || zone === "right"
    }

    function setBarPosition(pos) {
        const next = snapshot()
        next.bar.position = pos === "bottom" ? "bottom" : "top"
        save(next, false)
    }

    function setBarHeight(height) {
        const next = snapshot()
        next.bar.height = height
        save(next, false)
    }

    function setClockFormat24h(enabled) {
        const next = snapshot()
        next.bar.clockFormat24h = enabled === true
        save(next, false)
    }

    function insertWidgetAt(widgetTypeOrId, targetZone, targetIndex) {
        if (!_validZone(targetZone)) return
        const next = snapshot()
        let idToInsert = ""
        let idx = Number.isFinite(Number(targetIndex)) ? Math.round(Number(targetIndex)) : next.bar.layout[targetZone].length

        if (isFixedSpacer(widgetTypeOrId)) {
            idToInsert = _nextSpacerId(next.bar.layout, "fixed", spacerWidth(widgetTypeOrId))
        } else if (isFlexSpacer(widgetTypeOrId)) {
            idToInsert = _nextSpacerId(next.bar.layout, "flex", 0)
        } else {
            if (!barWidgets.some(w => w.id === widgetTypeOrId)) return
            idToInsert = widgetTypeOrId
            const oldIdx = next.bar.layout[targetZone].indexOf(idToInsert)
            if (oldIdx !== -1 && oldIdx < idx) idx -= 1
            for (const z of ["left", "center", "right"]) {
                next.bar.layout[z] = next.bar.layout[z].filter(id => id !== idToInsert)
            }
        }

        idx = Math.max(0, Math.min(idx, next.bar.layout[targetZone].length))
        next.bar.layout[targetZone].splice(idx, 0, idToInsert)
        save(next, false)
    }

    function addWidget(widgetId, zone) {
        const meta = widgetMeta(widgetId)
        if (!meta) return
        const target = _validZone(zone) ? zone : meta.defaultZone
        insertWidgetAt(widgetId, target, 9999)
    }

    function removeWidget(widgetId) {
        const next = snapshot()
        for (const z of ["left", "center", "right"]) {
            next.bar.layout[z] = next.bar.layout[z].filter(id => id !== widgetId)
        }
        save(next, false)
    }

    function moveBarItem(fromZone, fromIndex, toZone, toIndex) {
        if (!_validZone(fromZone) || !_validZone(toZone)) return
        const next = snapshot()
        const src = next.bar.layout[fromZone]
        if (fromIndex < 0 || fromIndex >= src.length) return
        const [moved] = src.splice(fromIndex, 1)
        const adj = (fromZone === toZone && toIndex > fromIndex) ? toIndex - 1 : toIndex
        const idx = Math.max(0, Math.min(adj, next.bar.layout[toZone].length))
        next.bar.layout[toZone].splice(idx, 0, moved)
        save(next, false)
    }

    function moveWidget(zone, fromIndex, toIndex) {
        if (!_validZone(zone)) return
        const next = snapshot()
        const list = next.bar.layout[zone]
        if (fromIndex < 0 || fromIndex >= list.length || toIndex < 0 || toIndex >= list.length || fromIndex === toIndex) {
            return
        }
        const [item] = list.splice(fromIndex, 1)
        list.splice(toIndex, 0, item)
        save(next, false)
    }

    function moveWidgetToZone(widgetId, targetZone) {
        if (!_validZone(targetZone) || !widgetMeta(widgetId)) return
        const next = snapshot()
        let found = false
        for (const z of ["left", "center", "right"]) {
            const idx = next.bar.layout[z].indexOf(widgetId)
            if (idx !== -1) {
                if (z === targetZone) return
                next.bar.layout[z].splice(idx, 1)
                found = true
            }
        }
        if (!found) return
        next.bar.layout[targetZone].push(widgetId)
        save(next, false)
    }

    function cycleSpacerWidth(spacerId) {
        if (!isFixedSpacer(spacerId)) return
        const current = spacerWidth(spacerId)
        const sizes = fixedSpacerSizes
        const pos = sizes.indexOf(current)
        const nextWidth = pos !== -1
            ? sizes[(pos + 1) % sizes.length]
            : (sizes.find(s => s > current) ?? sizes[0])
        const next = snapshot()
        const uid = _spacerUid(spacerId)
        const updatedId = "spacer:" + nextWidth + ":" + (Number.isInteger(uid) ? uid : 1)
        let changed = false
        for (const z of ["left", "center", "right"]) {
            const idx = next.bar.layout[z].indexOf(spacerId)
            if (idx !== -1) {
                next.bar.layout[z][idx] = updatedId
                changed = true
            }
        }
        if (changed) save(next, false)
    }

    function resetBarLayout() {
        const next = snapshot()
        next.bar.layout = {
            left: [...defaultBarLayout.left],
            center: [...defaultBarLayout.center],
            right: [...defaultBarLayout.right]
        }
        save(next, false)
    }

    function _writePayload(payload, shouldReload) {
        _reloadAfterSave = shouldReload === true
        saveProcess.command = [
            "sh", "-c",
            'mkdir -p "$(dirname "$1")" && printf "%s\\n" "$2" > "$1"',
            "sh",
            root.path,
            JSON.stringify(payload, null, 2)
        ]
        saveProcess.running = true
    }

    // Writes the settings JSON via Process (in-place so FileView receives the change)
    // and optionally reloads Hyprland once written.
    function save(nextSettings, shouldReloadHyprland) {
        const clean = normalized(nextSettings)
        const prevWallpaper = root.wallpaperPath
        const prevLive = root.liveWallpaper

        // Optimistically update reactive state so rapid edits stack cleanly.
        root.data = clean

        if (saveProcess.running) {
            _pendingPayload = clean
            _pendingReloadAfterSave = _pendingReloadAfterSave || (shouldReloadHyprland === true)
        } else {
            _writePayload(clean, shouldReloadHyprland)
        }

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
            if (saveProcess.running || root._pendingPayload !== null) return
            if (Object.keys(root.data).length > 0) root.data = ({})
            retry.start()
        }
        onLoaded: {
            // Ignore reads from an intermediate in-flight write so optimistic state stays intact.
            if (saveProcess.running || root._pendingPayload !== null) return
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
            if (root._pendingPayload !== null) {
                const next = root._pendingPayload
                const nextReload = root._pendingReloadAfterSave || (ok && root._reloadAfterSave)
                root._pendingPayload = null
                root._pendingReloadAfterSave = false
                root._writePayload(next, nextReload)
                return
            }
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
