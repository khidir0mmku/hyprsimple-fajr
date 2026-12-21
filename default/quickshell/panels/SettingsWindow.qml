import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.theme
import qs.components
import qs.system

// Settings panel for Bar and Wallpaper preferences.
// Reads live state from Settings (backed by FileView), writes JSON via Process,
// and reloads Hyprland once changes are applied.
PopupPanel {
    id: root

    panelWidth: Theme.panelWidthWide

    readonly property var barPositions: [
        { value: "top", label: "Top" },
        { value: "bottom", label: "Bottom" }
    ]

    readonly property int minBarHeight: 28
    readonly property int maxBarHeight: 48

    // Local draft values edited in the UI, synced from Settings on open and on live file updates.
    property string draftBarPosition: Settings.barPosition
    property int draftBarHeight: Settings.barHeight
    property bool draftShowWorkspaces: Settings.showWorkspaces
    property bool draftShowClock: Settings.showClock
    property bool draftClockFormat24h: Settings.clockFormat24h
    property bool draftShowSystemStats: Settings.showSystemStats
    property string draftWallpaperPath: Settings.wallpaperPath
    property bool draftLiveWallpaper: Settings.liveWallpaper

    // Fallback active wallpaper path cached by wallpaper-switcher.sh.
    property string cachedWallpaperPath: ""

    property string statusMessage: ""
    property bool statusError: false

    function syncFromSettings() {
        draftBarPosition = Settings.barPosition
        draftBarHeight = Settings.barHeight
        draftShowWorkspaces = Settings.showWorkspaces
        draftShowClock = Settings.showClock
        draftClockFormat24h = Settings.clockFormat24h
        draftShowSystemStats = Settings.showSystemStats
        draftWallpaperPath = Settings.wallpaperPath !== "" ? Settings.wallpaperPath : cachedWallpaperPath
        draftLiveWallpaper = Settings.liveWallpaper
    }

    function showStatus(message, isError) {
        statusMessage = message
        statusError = isError === true
        statusTimer.restart()
    }

    function applySettings() {
        Settings.save({
            bar: {
                position: draftBarPosition,
                height: draftBarHeight,
                showWorkspaces: draftShowWorkspaces,
                showClock: draftShowClock,
                clockFormat24h: draftClockFormat24h,
                showSystemStats: draftShowSystemStats
            },
            wallpaper: {
                path: draftWallpaperPath,
                liveCycle: draftLiveWallpaper
            }
        }, true)
    }

    onOpenChanged: {
        if (open) {
            currentWallpaperFile.reload()
            syncFromSettings()
            statusMessage = ""
        }
    }

    // Keep draft synced when settings.json changes externally via FileView.
    Connections {
        target: Settings
        function onDataChanged() {
            root.syncFromSettings()
        }
        function onSaved(ok) {
            if (!ok) root.showStatus("Failed to save settings.json", true)
        }
        function onHyprlandReloaded(ok) {
            root.showStatus(ok ? "Applied & reloaded Hyprland" : "Saved, but hyprctl reload failed", !ok)
        }
    }

    FileView {
        id: currentWallpaperFile
        path: Quickshell.env("HOME") + "/.cache/current_wallpaper_path"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            root.cachedWallpaperPath = text().trim()
            if (root.draftWallpaperPath === "") {
                root.draftWallpaperPath = root.cachedWallpaperPath
            }
        }
    }

    Timer {
        id: statusTimer
        interval: 3500
        onTriggered: root.statusMessage = ""
    }

    component ToggleRow: RowLayout {
        id: row

        property string title
        property string subtitle: ""
        property bool checked: false
        signal toggled()

        width: parent.width
        spacing: Theme.sm

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            StyledText {
                Layout.fillWidth: true
                text: row.title
                elide: Text.ElideRight
            }

            StyledText {
                Layout.fillWidth: true
                visible: row.subtitle !== ""
                text: row.subtitle
                color: Theme.muted
                font.pixelSize: Theme.fontSizeSmall
                elide: Text.ElideRight
            }
        }

        Toggle {
            checked: row.checked
            onToggled: row.toggled()
        }
    }

    // Header
    RowLayout {
        width: parent.width
        spacing: Theme.sm

        Icon {
            text: Theme.icon.settings
            color: Theme.accent
        }

        StyledText {
            Layout.fillWidth: true
            text: "Settings"
            font.bold: true
        }

        IconButton {
            icon: Theme.icon.refresh
            busy: Settings.reloading
            onClicked: Settings.reloadHyprland()
        }
    }

    // ---- Bar settings -------------------------------------------------------
    SectionLabel {
        topPadding: Theme.xs
        text: "Bar"
    }

    RowLayout {
        width: parent.width
        spacing: Theme.sm

        StyledText {
            Layout.fillWidth: true
            text: "Position"
        }

        Segmented {
            options: root.barPositions
            value: root.draftBarPosition
            onChanged: value => root.draftBarPosition = value
        }
    }

    Column {
        width: parent.width
        spacing: Theme.xs

        RowLayout {
            width: parent.width
            spacing: Theme.sm

            StyledText {
                Layout.fillWidth: true
                text: "Height"
            }

            StyledText {
                text: `${root.draftBarHeight} px`
                color: Theme.muted
                font.pixelSize: Theme.fontSizeSmall
            }
        }

        Slider {
            width: parent.width
            value: (root.draftBarHeight - root.minBarHeight) / (root.maxBarHeight - root.minBarHeight)
            onMoved: v => {
                root.draftBarHeight = Math.round(root.minBarHeight + v * (root.maxBarHeight - root.minBarHeight))
            }
        }
    }

    ToggleRow {
        title: "Show workspaces"
        checked: root.draftShowWorkspaces
        onToggled: root.draftShowWorkspaces = !root.draftShowWorkspaces
    }

    ToggleRow {
        title: "Show clock"
        checked: root.draftShowClock
        onToggled: root.draftShowClock = !root.draftShowClock
    }

    ToggleRow {
        visible: root.draftShowClock
        title: "24-hour clock"
        checked: root.draftClockFormat24h
        onToggled: root.draftClockFormat24h = !root.draftClockFormat24h
    }

    ToggleRow {
        title: "Show system stats"
        subtitle: "CPU & memory indicator on the bar"
        checked: root.draftShowSystemStats
        onToggled: root.draftShowSystemStats = !root.draftShowSystemStats
    }

    // ---- Wallpaper settings -------------------------------------------------
    SectionLabel {
        topPadding: Theme.sm
        text: "Wallpaper"
    }

    RowLayout {
        width: parent.width
        spacing: Theme.sm

        TextField {
            Layout.fillWidth: true
            text: root.draftWallpaperPath
            placeholder: "/path/to/wallpaper.png"
            onTextChanged: root.draftWallpaperPath = text
            onAccepted: root.applySettings()
        }

        TextButton {
            text: "Pick"
            onClicked: root.bar.openPanel = "wallpapers"
        }
    }

    ToggleRow {
        title: "Live wallpaper"
        subtitle: "Cycle theme wallpapers every 30s"
        checked: root.draftLiveWallpaper
        onToggled: root.draftLiveWallpaper = !root.draftLiveWallpaper
    }

    // ---- Footer -------------------------------------------------------------
    StyledText {
        visible: root.statusMessage !== ""
        width: parent.width
        topPadding: Theme.xs
        text: root.statusMessage
        color: root.statusError ? Theme.danger : Theme.accent
        font.pixelSize: Theme.fontSizeSmall
        wrapMode: Text.WordWrap
    }

    RowLayout {
        width: parent.width
        spacing: Theme.sm

        TextButton {
            text: "Reset"
            onClicked: Settings.reset(true)
        }

        Item { Layout.fillWidth: true }

        TextButton {
            text: "Reload Hyprland"
            onClicked: Settings.reloadHyprland()
        }

        TextButton {
            text: "Apply"
            filled: true
            onClicked: root.applySettings()
        }
    }
}
