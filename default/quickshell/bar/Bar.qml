import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import qs.plugins
import qs.theme
import qs.components
import qs.panels
import qs.system
import qs.notifications

// Bar flush to the top or bottom edge with customizable capsule widgets driven by Settings.
PanelWindow {
    id: bar

    required property var pluginRegistry
    required property var modelData
    // Open panel: "", "notifications", "launcher", "clipboard", "themes", "wallpapers", "record", "keybinds", "calendar", "system", "mic", "volume", "network", "bluetooth", "settings" or "power".
    property string openPanel: ""
    // The bar with a panel open, on any monitor, or null. Opening one here closes it there.
    required property var panelOwner
    signal opened(var opener)
    onOpenPanelChanged: if (openPanel !== "") opened(bar)

    // A screen recording is running. Set over ipc and checked in shell.qml.
    required property bool recording

    function toggle(name) {
        openPanel = openPanel === name ? "" : name
    }

    // Dynamic widget anchor registry so popups follow widgets across zones or fall back to center.
    property var widgetAnchors: ({})

    function registerAnchor(widgetId, item) {
        const next = Object.assign({}, widgetAnchors)
        next[widgetId] = item
        widgetAnchors = next
    }

    function unregisterAnchor(widgetId, item) {
        if (widgetAnchors[widgetId] !== item) return
        const next = Object.assign({}, widgetAnchors)
        delete next[widgetId]
        widgetAnchors = next
    }

    function anchorFor(widgetId) {
        return widgetAnchors[widgetId] ?? centerAnchor
    }

    function widgetComponent(widgetId) {
        if (Settings.isSpacer(widgetId)) return spacerWidget
        switch (widgetId) {
            case "workspaces": return workspacesWidget
            case "clock": return clockWidget
            case "system": return systemWidget
            case "mic": return micWidget
            case "volume": return volumeWidget
            case "network": return networkWidget
            case "bluetooth": return bluetoothWidget
            case "notifications": return notificationsWidget
            case "awake": return awakeWidget
            case "battery": return batteryWidget
            case "settings": return settingsWidget
            case "power": return powerWidget
            case "launcher": return launcherWidget
            case "activeWindow": return activeWindowWidget
            case "cpu": return cpuWidget
            case "themes": return themesWidget
            case "wallpapers": return wallpapersWidget
            case "clipboard": return clipboardWidget
            case "record": return recordWidget
            case "keybinds": return keybindsWidget
            default: return null
        }
    }

    Connections {
        target: Settings
        function onEditModeChanged() {
            if (Settings.editMode && bar.openPanel !== "") bar.openPanel = ""
        }
    }

    screen: modelData
    anchors {
        top: Settings.barPosition !== "bottom"
        bottom: Settings.barPosition === "bottom"
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Auto
    implicitHeight: Settings.barHeight
    color: Theme.bg
    Behavior on color { CAnim {} }

    // One of each for every bar, made in shell.qml.
    required property Stats stats
    required property Idle idle
    required property var themeCreator

    // What hyprsimple-update --check last found newer, or "" when it found
    // nothing. Left as it was when origin could not be asked.
    property string updateAvailable: ""

    Process {
        id: updateCheck
        command: [Quickshell.env("HOME") + "/.local/bin/hyprsimple-update.sh", "--check"]
        stdout: StdioCollector { id: updateCheckOut }
        onExited: exitCode => {
            if (exitCode === 0) bar.updateAvailable = updateCheckOut.text.trim()
            else if (exitCode === 1) bar.updateAvailable = ""
        }
    }

    // Asks again now. hyprsimple-update calls it through shell.qml once it has
    // run, so the icon does not outlive the update it offered.
    function checkUpdate() {
        updateCheck.running = true
    }

    // A minute after the bar starts, then every six hours.
    Timer {
        interval: 60 * 1000
        running: true
        repeat: true
        onTriggered: {
            interval = 6 * 60 * 60 * 1000
            updateCheck.running = true
        }
    }

    // Non-zero center fallback anchor when a panel's widget is removed from the bar.
    Item {
        id: centerAnchor
        anchors.centerIn: parent
        width: 2
        height: 2
    }

    component BarZone: Row {
        id: zoneRow

        required property string zone
        property real flexUnit: 0
        readonly property var widgetIds: Settings.barLayout?.[zone] ?? []
        readonly property int flexCount: widgetIds.filter(id => Settings.isFlexSpacer(id)).length

        readonly property int visibleCount: {
            let count = 0
            for (let i = 0; i < zoneRepeater.count; i++) {
                const slotItem = zoneRepeater.itemAt(i)
                if (slotItem && slotItem.visible) count++
            }
            return count
        }

        readonly property real baseWidth: {
            let total = 0
            let vis = 0
            for (let i = 0; i < zoneRepeater.count; i++) {
                const slotItem = zoneRepeater.itemAt(i)
                if (!slotItem || !slotItem.visible) continue
                vis++
                total += slotItem.nonFlexWidth
            }
            return total + Math.max(0, vis - 1) * spacing
        }

        spacing: Theme.sm
        visible: widgetIds.length > 0

        Repeater {
            id: zoneRepeater
            model: zoneRow.widgetIds

            Loader {
                id: slot

                required property string modelData
                property string registeredId: ""
                property Item registeredItem: null
                readonly property bool isSpacerItem: Settings.isSpacer(modelData)
                readonly property bool isFlexItem: Settings.isFlexSpacer(modelData)
                readonly property real spacerSpan: Settings.isFixedSpacer(modelData)
                    ? Settings.spacerWidth(modelData)
                    : (isFlexItem ? Math.max(0, zoneRow.flexUnit) : 0)
                readonly property real nonFlexWidth: !visible || isFlexItem
                    ? 0
                    : (Settings.isFixedSpacer(modelData)
                        ? Settings.spacerWidth(modelData)
                        : (item ? item.implicitWidth : 0))

                active: true
                sourceComponent: bar.widgetComponent(modelData)
                visible: modelData === "mic" ? Pipewire.defaultAudioSource !== null
                    : modelData === "volume" ? Pipewire.defaultAudioSink !== null
                    : modelData === "bluetooth" ? Bluetooth.defaultAdapter !== null
                    : modelData === "battery" ? (UPower.displayDevice?.isLaptopBattery ?? false)
                    : modelData === "activeWindow" ? (Hyprland.activeToplevel?.title ?? "") !== ""
                    : true

                function syncAnchor() {
                    if (registeredItem && registeredId !== "") {
                        bar.unregisterAnchor(registeredId, registeredItem)
                    }
                    if (isSpacerItem) {
                        registeredId = ""
                        registeredItem = null
                        return
                    }
                    registeredId = modelData
                    registeredItem = item
                    if (registeredItem && registeredId !== "") {
                        bar.registerAnchor(registeredId, registeredItem)
                    }
                }

                onSpacerSpanChanged: if (isSpacerItem && item) item.span = spacerSpan
                onItemChanged: {
                    if (isSpacerItem && item) item.span = spacerSpan
                    syncAnchor()
                }
                onModelDataChanged: syncAnchor()
                Component.onDestruction: {
                    if (registeredItem && registeredId !== "") {
                        bar.unregisterAnchor(registeredId, registeredItem)
                    }
                }
            }
        }
    }

    // ---- Widget catalog components ------------------------------------------
    Component {
        id: spacerWidget
        Item {
            property real span: 0
            implicitWidth: span
            implicitHeight: Theme.capsule
        }
    }

    Component {
        id: workspacesWidget
        Workspaces {
            monitor: Hyprland.monitorFor(bar.screen)
        }
    }

    Component {
        id: clockWidget
        Clock {
            use24Hour: Settings.clockFormat24h
            active: bar.openPanel === "calendar"
            onClicked: bar.toggle("calendar")
        }
    }

    Component {
        id: systemWidget
        Capsule {
            StatusButton {
                icon: Theme.icon.ram
                label: `${Math.round(bar.stats.memory * 100)}%`
                tooltip: `CPU ${Math.round(bar.stats.cpu * 100)}%, memory ${bar.stats.memoryUsedGiB.toFixed(1)} of ${bar.stats.memoryTotalGiB.toFixed(1)} GiB`
                active: bar.openPanel === "system"
                onClicked: bar.toggle("system")
            }
        }
    }

    Component {
        id: cpuWidget
        Capsule {
            StatusButton {
                icon: Theme.icon.cpu
                label: `${Math.round(bar.stats.cpu * 100)}%`
                tooltip: `CPU ${Math.round(bar.stats.cpu * 100)}%, memory ${bar.stats.memoryUsedGiB.toFixed(1)} of ${bar.stats.memoryTotalGiB.toFixed(1)} GiB`
                active: bar.openPanel === "system"
                onClicked: bar.toggle("system")
            }
        }
    }

    Component {
        id: micWidget
        Capsule {
            AudioButton {
                node: Pipewire.defaultAudioSource
                levels: Theme.icon.mic
                mutedIcon: Theme.icon.micMuted
                name: "Microphone"
                active: bar.openPanel === "mic"
                onClicked: bar.toggle("mic")
            }
        }
    }

    Component {
        id: volumeWidget
        Capsule {
            AudioButton {
                node: Pipewire.defaultAudioSink
                levels: Theme.icon.volume
                mutedIcon: Theme.icon.volumeMuted
                name: "Volume"
                active: bar.openPanel === "volume"
                onClicked: bar.toggle("volume")
            }
        }
    }

    Component {
        id: networkWidget
        Capsule {
            NetworkButton {
                active: bar.openPanel === "network"
                onClicked: bar.toggle("network")
            }
        }
    }

    Component {
        id: bluetoothWidget
        Capsule {
            BluetoothButton {
                active: bar.openPanel === "bluetooth"
                onClicked: bar.toggle("bluetooth")
            }
        }
    }

    Component {
        id: notificationsWidget
        Capsule {
            // Lit while there are notifications not yet looked at.
            StatusButton {
                icon: Notifications.silent ? Theme.icon.bellOff : Theme.icon.bell
                label: Notifications.unread > 0 ? String(Notifications.unread) : ""
                tooltip: Notifications.silent ? "Notifications, do not disturb is on" : "Notifications"
                active: bar.openPanel === "notifications"
                highlighted: Notifications.unread > 0
                dim: Notifications.silent
                onClicked: bar.toggle("notifications")
            }
        }
    }

    Component {
        id: awakeWidget
        Capsule {
            AwakeButton { idle: bar.idle }
        }
    }

    Component {
        id: batteryWidget
        Capsule {
            BatteryButton {}
        }
    }

    Component {
        id: settingsWidget
        Capsule {
            StatusButton {
                icon: Theme.icon.settings
                tooltip: "Settings"
                active: bar.openPanel === "settings"
                onClicked: bar.toggle("settings")
            }
        }
    }

    Component {
        id: powerWidget
        Capsule {
            StatusButton {
                icon: Theme.icon.power
                tooltip: "Power menu"
                active: bar.openPanel === "power"
                onClicked: bar.toggle("power")
            }
        }
    }

    Component {
        id: launcherWidget
        Capsule {
            StatusButton {
                icon: Theme.icon.apps
                tooltip: "App launcher"
                active: bar.openPanel === "launcher"
                onClicked: bar.toggle("launcher")
            }
        }
    }

    Component {
        id: activeWindowWidget
        Capsule {
            id: activeWindowCapsule
            readonly property string windowTitle: Hyprland.activeToplevel?.title ?? ""

            Row {
                leftPadding: Theme.xs
                rightPadding: Theme.xs
                spacing: Theme.xs

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Theme.icon.window
                    color: Theme.secondary
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: activeWindowCapsule.windowTitle
                    width: Math.min(implicitWidth, 240)
                    elide: Text.ElideRight
                }
            }
        }
    }

    Component {
        id: themesWidget
        Capsule {
            StatusButton {
                icon: Theme.icon.palette
                tooltip: "Theme picker"
                active: bar.openPanel === "themes"
                onClicked: bar.toggle("themes")
            }
        }
    }

    Component {
        id: wallpapersWidget
        Capsule {
            StatusButton {
                icon: Theme.icon.wallpaper
                tooltip: "Wallpaper picker"
                active: bar.openPanel === "wallpapers"
                onClicked: bar.toggle("wallpapers")
            }
        }
    }

    Component {
        id: clipboardWidget
        Capsule {
            StatusButton {
                icon: Theme.icon.clipboard
                tooltip: "Clipboard"
                active: bar.openPanel === "clipboard"
                onClicked: bar.toggle("clipboard")
            }
        }
    }

    Component {
        id: recordWidget
        Capsule {
            StatusButton {
                icon: Theme.icon.recording
                tooltip: bar.recording ? "Recording" : "Record screen"
                active: bar.openPanel === "record"
                highlighted: bar.recording
                alert: bar.recording
                onClicked: bar.toggle("record")
            }
        }
    }

    Component {
        id: keybindsWidget
        Capsule {
            StatusButton {
                icon: Theme.icon.keyboard
                tooltip: "Keybindings"
                active: bar.openPanel === "keybinds"
                onClicked: bar.toggle("keybinds")
            }
        }
    }

    // ---- Bar zones ----------------------------------------------------------
    readonly property real _recExtra: recCapsule.visible ? recCapsule.implicitWidth + Theme.sm : 0
    readonly property real _updateExtra: updateCapsule.visible ? updateCapsule.implicitWidth + Theme.sm : 0
    readonly property real _leftPluginExtra: leftPluginSlot.implicitWidth > 0 ? leftPluginSlot.implicitWidth + Theme.sm : 0
    readonly property real _centerPluginExtra: centerPluginSlot.implicitWidth > 0 ? centerPluginSlot.implicitWidth + Theme.sm : 0
    readonly property real _rightPluginExtra: rightPluginSlot.implicitWidth > 0 ? rightPluginSlot.implicitWidth + Theme.sm : 0
    readonly property bool _hasCenter: centerGroup.visibleCount > 0 || centerPluginSlot.implicitWidth > 0

    readonly property real leftFlexUnit: {
        if (leftZone.flexCount <= 0) return 0
        if (_hasCenter) {
            const centerNaturalLeft = (bar.width - centerGroup.baseWidth) / 2
            const leftAvail = centerNaturalLeft - Theme.sm - Theme.barInset - leftZone.baseWidth - _recExtra - _leftPluginExtra
            return Math.max(0, leftAvail / leftZone.flexCount)
        }
        const totalFlex = leftZone.flexCount + rightZone.flexCount
        const totalAvail = Math.max(0, bar.width - 2 * Theme.barInset - leftZone.baseWidth - _recExtra - _leftPluginExtra - rightZone.baseWidth - _updateExtra - _rightPluginExtra - Theme.sm)
        return totalFlex > 0 ? totalAvail / totalFlex : 0
    }

    readonly property real rightFlexUnit: {
        if (rightZone.flexCount <= 0) return 0
        if (_hasCenter) {
            const centerNaturalRight = (bar.width + centerGroup.baseWidth) / 2 + _centerPluginExtra
            const rightAvail = bar.width - Theme.barInset - (centerNaturalRight + Theme.sm) - rightZone.baseWidth - _updateExtra - _rightPluginExtra
            return Math.max(0, rightAvail / rightZone.flexCount)
        }
        const totalFlex = leftZone.flexCount + rightZone.flexCount
        const totalAvail = Math.max(0, bar.width - 2 * Theme.barInset - leftZone.baseWidth - _recExtra - _leftPluginExtra - rightZone.baseWidth - _updateExtra - _rightPluginExtra - Theme.sm)
        return totalFlex > 0 ? totalAvail / totalFlex : 0
    }

    readonly property real centerFlexUnit: {
        if (centerGroup.flexCount <= 0 || leftZone.flexCount > 0 || rightZone.flexCount > 0) return 0
        const centerNaturalLeft = (bar.width - centerGroup.baseWidth) / 2
        const centerNaturalRight = (bar.width + centerGroup.baseWidth) / 2 + _centerPluginExtra
        const leftEnd = Theme.barInset + leftZone.baseWidth + _recExtra + _leftPluginExtra
        const rightStart = bar.width - Theme.barInset - rightZone.baseWidth - _updateExtra - _rightPluginExtra
        const availLeft = centerNaturalLeft - Theme.sm - leftEnd
        const availRight = rightStart - (centerNaturalRight + Theme.sm)
        return Math.max(0, 2 * Math.min(availLeft, availRight) / centerGroup.flexCount)
    }

    Row {
        id: leftGroup
        anchors { left: parent.left; leftMargin: Theme.barInset; verticalCenter: parent.verticalCenter }
        spacing: Theme.sm

        BarZone {
            id: leftZone
            zone: "left"
            flexUnit: bar.leftFlexUnit
        }

        // Shown while recording. Clicking it stops the recording.
        Capsule {
            id: recCapsule
            visible: bar.recording

            StatusButton {
                icon: Theme.icon.recording
                label: "REC"
                alert: true
                tooltip: "Recording. Click to stop"
                onClicked: Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/screen-record.sh", "stop"])
            }
        }
    }

    BarZone {
        id: centerGroup
        anchors.centerIn: parent
        zone: "center"
        flexUnit: bar.centerFlexUnit
    }

    // Slots sit beside the built-in groups, keeping their anchors intact.
    PluginSlot {
        id: leftPluginSlot
        registry: bar.pluginRegistry
        bar: bar
        placement: "left"
        anchors { left: leftGroup.right; leftMargin: Theme.sm; verticalCenter: parent.verticalCenter }
    }
    PluginSlot {
        id: centerPluginSlot
        registry: bar.pluginRegistry
        bar: bar
        placement: "center"
        anchors { left: centerGroup.right; leftMargin: Theme.sm; verticalCenter: parent.verticalCenter }
    }
    PluginSlot {
        id: rightPluginSlot
        registry: bar.pluginRegistry
        bar: bar
        placement: "right"
        anchors { right: rightGroup.left; rightMargin: Theme.sm; verticalCenter: parent.verticalCenter }
    }

    Row {
        id: rightGroup
        anchors { right: parent.right; rightMargin: Theme.barInset; verticalCenter: parent.verticalCenter }
        spacing: Theme.sm

        // Shown once a check has found something newer on this channel.
        Capsule {
            id: updateCapsule
            visible: bar.updateAvailable !== ""

            StatusButton {
                icon: Theme.icon.update
                highlighted: true
                tooltip: `Update available: ${bar.updateAvailable}. Click to update`
                onClicked: Quickshell.execDetached(["ghostty", "-e", "bash", "-lc",
                    "~/.local/bin/hyprsimple-update.sh; echo; read -rp 'Press enter to close '"])
            }
        }

        BarZone {
            id: rightZone
            zone: "right"
            flexUnit: bar.rightFlexUnit
        }
    }

    // ---- Panels and drawers -------------------------------------------------
    LauncherPanel {
        bar: bar
    }

    NotificationSidebar {
        bar: bar
    }

    SettingsWindow {
        bar: bar
    }

    BarEditOverlay {
        bar: bar
    }

    ClipboardPanel {
        bar: bar
        name: "clipboard"
        anchorItem: bar.widgetAnchors["clipboard"] ?? centerAnchor
    }

    OtherScreenCatcher { bar: bar }

    // The theme and wallpaper pickers list their choices and apply the picked one
    // through hyprsimple's own scripts.
    ImagePickerPanel {
        bar: bar
        name: "themes"
        anchorItem: bar.widgetAnchors["themes"] ?? centerAnchor
        title: "Theme"
        themeCreator: bar.themeCreator
        listCommand: ["sh", "-c", '"$HOME/.local/bin/hyprsimple-theme-picker.sh" | "$HOME/.local/bin/hyprsimple-thumbnails.sh"']
        currentCommand: ["sh", "-c", 't=$(readlink "$HOME/.config/hypr/theme-active.lua" 2>/dev/null) || exit 0; d=$(dirname "$t"); case "$(basename "$d")" in generated|hypr) basename "$(dirname "$d")" ;; *) basename "$d" ;; esac']
        applyCommand: [Quickshell.env("HOME") + "/.local/bin/theme-switcher.sh"]
    }

    ImagePickerPanel {
        bar: bar
        name: "wallpapers"
        anchorItem: bar.widgetAnchors["wallpapers"] ?? centerAnchor
        title: "Wallpaper"
        listCommand: ["sh", "-c", '"$HOME/.local/bin/hyprsimple-wallpaper-picker.sh" | "$HOME/.local/bin/hyprsimple-thumbnails.sh"']
        currentCommand: ["cat", Quickshell.env("HOME") + "/.cache/current_wallpaper_path"]
        applyCommand: [Quickshell.env("HOME") + "/.local/bin/wallpaper-switcher.sh", "apply"]
        // The last tile asks for image files and copies them into the theme.
        addCommand: [Quickshell.env("HOME") + "/.local/bin/wallpaper-switcher.sh", "add"]
        addLabel: "Add wallpapers"
        // Asked about first, in the panel, and never the theme's last one.
        deleteCommand: [Quickshell.env("HOME") + "/.local/bin/wallpaper-switcher.sh", "delete"]
        // Live wallpaper, which the flag file records.
        switchLabel: "Cycle through these every 30 seconds"
        switchStateCommand: ["test", "-f", Quickshell.env("HOME") + "/.cache/live_wallpaper_enabled"]
        switchCommand: [Quickshell.env("HOME") + "/.local/bin/toggle-live-wallpaper.sh"]
    }

    // Recordings are made by hyprsimple's own script. The panel only chooses what
    // to record. Screenshots have no panel: Print goes straight to picking an area.
    CapturePanel {
        bar: bar
        name: "record"
        anchorItem: bar.widgetAnchors["record"] ?? centerAnchor
        title: bar.recording ? "Recording" : "Record"
        actionLabel: "Start recording"
        running: bar.recording
        stopLabel: "Stop recording"
        stopCommand: [Quickshell.env("HOME") + "/.local/bin/screen-record.sh", "stop"]
        groups: [
            { name: "Area", options: [{ value: "region", label: "Region" }, { value: "window", label: "Window" }, { value: "output", label: "Screen" }] },
            { name: "Audio", options: [{ value: "mic", label: "Microphone" }, { value: "internal", label: "System" }, { value: "none", label: "None" }] }
        ]
        windowValue: "window"
        // The window's place, when one was chosen, goes last. Without it the recorder asks on screen.
        commandFor: (values, geometry) => [Quickshell.env("HOME") + "/.local/bin/screen-record.sh", ...values, ...(geometry !== "" ? [geometry] : [])]
    }

    // The list comes from hyprsimple's own script, which reads it from Hyprland.
    KeybindsPanel {
        bar: bar
        name: "keybinds"
        anchorItem: bar.widgetAnchors["keybinds"] ?? centerAnchor
        listCommand: [Quickshell.env("HOME") + "/.local/bin/show-keybindings.sh", "--list"]
    }

    CalendarPanel {
        bar: bar
        name: "calendar"
        anchorItem: bar.widgetAnchors["clock"] ?? centerAnchor
    }

    SystemPanel {
        bar: bar
        name: "system"
        anchorItem: bar.widgetAnchors["system"] ?? bar.widgetAnchors["cpu"] ?? centerAnchor
        stats: bar.stats
    }

    AudioPanel {
        bar: bar
        name: "mic"
        anchorItem: bar.widgetAnchors["mic"] ?? centerAnchor
        output: false
        title: "Microphone"
        levels: Theme.icon.mic
        mutedIcon: Theme.icon.micMuted
    }

    AudioPanel {
        bar: bar
        name: "volume"
        anchorItem: bar.widgetAnchors["volume"] ?? centerAnchor
        output: true
        title: "Volume"
        levels: Theme.icon.volume
        mutedIcon: Theme.icon.volumeMuted
    }

    NetworkPanel {
        bar: bar
        name: "network"
        anchorItem: bar.widgetAnchors["network"] ?? centerAnchor
    }

    BluetoothPanel {
        bar: bar
        name: "bluetooth"
        anchorItem: bar.widgetAnchors["bluetooth"] ?? centerAnchor
    }

    PowerPanel {
        bar: bar
        name: "power"
        anchorItem: bar.widgetAnchors["power"] ?? centerAnchor
    }
}
