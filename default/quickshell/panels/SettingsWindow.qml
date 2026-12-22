import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.theme
import qs.components
import qs.system

// Wide categorized settings drawer matching NotificationSidebar.
// Reads live state from Settings (backed by FileView), writes JSON via Process,
// lets users customize Bar widgets KDE Plasma-style, and reloads Hyprland.
SidePanel {
    id: panel

    name: "settings"
    edge: "right"
    panelWidth: Math.min(Theme.settingsWidth, Math.max(Theme.sidebarWidth, (bar?.screen?.width ?? Theme.settingsWidth) - 80))

    readonly property var categories: [
        { key: "bar", label: "Bar", subtitle: "Layout, appearance & widgets", icon: Theme.icon.widgets },
        { key: "wallpaper", label: "Wallpaper", subtitle: "Background image & cycling", icon: Theme.icon.wallpaper },
        { key: "system", label: "System", subtitle: "Reload, restart & config file", icon: Theme.icon.tune }
    ]

    readonly property var barPositions: [
        { value: "top", label: "Top" },
        { value: "bottom", label: "Bottom" }
    ]

    readonly property var zoneMeta: [
        { key: "left", label: "Left", shortLabel: "L" },
        { key: "center", label: "Center", shortLabel: "C" },
        { key: "right", label: "Right", shortLabel: "R" }
    ]

    readonly property int minBarHeight: 28
    readonly property int maxBarHeight: 48

    property string activeCategory: "bar"
    property string activeZone: "right"
    property int sliderBarHeight: Settings.barHeight
    property bool draftLiveWallpaper: Settings.liveWallpaper
    property string cachedWallpaperPath: ""
    property string statusMessage: ""
    property bool statusError: false
    property bool resetArmed: false

    readonly property var activeCategoryMeta: categories.find(c => c.key === activeCategory) ?? categories[0]
    readonly property int totalActiveWidgets: (Settings.barLayout?.left?.length ?? 0) + (Settings.barLayout?.center?.length ?? 0) + (Settings.barLayout?.right?.length ?? 0)
    readonly property var activeZoneWidgets: Settings.barLayout?.[activeZone] ?? []
    readonly property var zoneOptions: [
        { value: "left", label: `Left (${Settings.barLayout?.left?.length ?? 0})` },
        { value: "center", label: `Center (${Settings.barLayout?.center?.length ?? 0})` },
        { value: "right", label: `Right (${Settings.barLayout?.right?.length ?? 0})` }
    ]
    readonly property string activeZoneLabel: {
        const match = zoneMeta.find(z => z.key === activeZone)
        return match ? match.label : "Right"
    }
    readonly property var availableWidgets: {
        const query = (widgetFilter?.text ?? "").trim().toLowerCase()
        return Settings.barWidgets.filter(w => {
            if (Settings.hasWidget(w.id)) return false
            if (query === "") return true
            return w.label.toLowerCase().includes(query)
                || w.description.toLowerCase().includes(query)
                || w.id.toLowerCase().includes(query)
        })
    }
    readonly property string effectiveWallpaperPath: {
        const typed = (wallpaperInput?.text ?? "").trim()
        return typed !== "" ? typed : cachedWallpaperPath
    }
    readonly property string wallpaperFileName: {
        const p = effectiveWallpaperPath
        if (p === "") return ""
        const parts = p.split("/")
        return parts[parts.length - 1]
    }

    function syncWallpaperDraft() {
        wallpaperInput.text = Settings.wallpaperPath !== "" ? Settings.wallpaperPath : cachedWallpaperPath
        draftLiveWallpaper = Settings.liveWallpaper
    }

    function showStatus(message, isError) {
        statusMessage = message
        statusError = isError === true
        statusTimer.restart()
    }

    function applySettings() {
        heightDebounce.stop()
        const next = Settings.snapshot()
        next.bar.height = sliderBarHeight
        next.wallpaper.path = wallpaperInput.text.trim()
        next.wallpaper.liveCycle = draftLiveWallpaper
        Settings.save(next, true)
    }

    function triggerReset() {
        if (!resetArmed) {
            resetArmed = true
            resetArmTimer.restart()
            return
        }
        resetArmed = false
        resetArmTimer.stop()
        heightDebounce.stop()
        sliderBarHeight = Settings.defaults.bar.height
        Settings.reset(true)
        wallpaperInput.text = cachedWallpaperPath
        draftLiveWallpaper = Settings.defaults.wallpaper.liveCycle
    }

    function openBarEditor() {
        const s = panel.bar?.screen?.name ?? ""
        panel.dismiss()
        Settings.startEditBar(s)
    }

    onActiveCategoryChanged: contentScroll.contentY = 0
    onOpenChanged: {
        if (open) {
            currentWallpaperFile.reload()
            sliderBarHeight = Settings.barHeight
            syncWallpaperDraft()
            statusMessage = ""
            resetArmed = false
            resetArmTimer.stop()
        } else {
            resetArmed = false
            resetArmTimer.stop()
        }
    }

    Connections {
        target: Settings
        function onBarHeightChanged() {
            if (!heightDebounce.running) panel.sliderBarHeight = Settings.barHeight
        }
        function onWallpaperPathChanged() {
            panel.wallpaperInputSync()
        }
        function onLiveWallpaperChanged() {
            panel.draftLiveWallpaper = Settings.liveWallpaper
        }
        function onSaved(ok) {
            if (!ok) panel.showStatus("Failed to save settings.json", true)
        }
        function onHyprlandReloaded(ok) {
            panel.showStatus(ok ? "Applied & reloaded Hyprland" : "Saved, but hyprctl reload failed", !ok)
        }
    }

    function wallpaperInputSync() {
        wallpaperInput.text = Settings.wallpaperPath !== "" ? Settings.wallpaperPath : cachedWallpaperPath
    }

    FileView {
        id: currentWallpaperFile
        path: Quickshell.env("HOME") + "/.cache/current_wallpaper_path"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            panel.cachedWallpaperPath = text().trim()
            if (wallpaperInput.text.trim() === "" && Settings.wallpaperPath === "") {
                wallpaperInput.text = panel.cachedWallpaperPath
            }
        }
    }

    Timer {
        id: heightDebounce
        interval: 150
        onTriggered: Settings.setBarHeight(panel.sliderBarHeight)
    }

    Timer {
        id: statusTimer
        interval: 3500
        onTriggered: panel.statusMessage = ""
    }

    Timer {
        id: resetArmTimer
        interval: 3000
        onTriggered: panel.resetArmed = false
    }

    component ToggleRow: RowLayout {
        id: row

        property string title
        property string subtitle: ""
        property bool checked: false
        signal toggled()

        width: parent ? parent.width : 0
        spacing: Theme.sm

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.fillHeight: false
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

    component ZoneChip: Rectangle {
        id: chip

        property string label
        property bool selected: false
        signal clicked()

        implicitWidth: 24
        implicitHeight: 22
        radius: Theme.capsuleInnerRadius
        color: selected ? Theme.accent : Theme.tint(Theme.tintHover)
        Behavior on color { CAnim {} }

        StyledText {
            anchors.centerIn: parent
            text: chip.label
            color: chip.selected ? Theme.onAccent : Theme.muted
            font.pixelSize: Theme.fontSizeSmall
            font.weight: chip.selected ? Font.Bold : Font.Normal
        }

        StateLayer {
            radius: chip.radius
            onClicked: chip.clicked()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Theme.md
        opacity: Math.max(0, Math.min(1, panel.progress))

        // ---- Header ---------------------------------------------------------
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            spacing: Theme.sm

            Icon {
                text: Theme.icon.settings
                color: Theme.accent
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.fillHeight: false
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    text: "Settings"
                    font.bold: true
                }

                StyledText {
                    Layout.fillWidth: true
                    text: panel.activeCategoryMeta.subtitle
                    color: Theme.muted
                    font.pixelSize: Theme.fontSizeSmall
                    elide: Text.ElideRight
                }
            }

            TextButton {
                visible: panel.activeCategory === "bar"
                text: "Edit Bar"
                filled: true
                onClicked: panel.openBarEditor()
            }

            IconButton {
                icon: Theme.icon.refresh
                busy: Settings.reloading
                onClicked: Settings.reloadHyprland()
            }

            IconButton {
                icon: Theme.icon.close
                onClicked: panel.dismiss()
            }
        }

        // ---- Split body: fixed category rail + remaining scrollable content -
        Item {
            id: splitBody
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: 1

            // Left category rail
            ColumnLayout {
                id: categoryRail
                anchors {
                    left: parent.left
                    top: parent.top
                    bottom: parent.bottom
                }
                width: 152
                spacing: Theme.xs

                SectionLabel {
                    leftPadding: Theme.sm
                    bottomPadding: Theme.xs
                    text: "Categories"
                }

                Repeater {
                    model: panel.categories

                    Rectangle {
                        id: catItem

                        required property var modelData
                        readonly property bool selected: panel.activeCategory === modelData.key

                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        implicitHeight: Theme.rowHeight + Theme.xs
                        radius: Theme.radius
                        color: selected ? Theme.tint(Theme.tintSelected) : "transparent"
                        border.width: selected ? 1 : 0
                        border.color: selected ? Theme.accent : "transparent"
                        Behavior on color { CAnim {} }

                        RowLayout {
                            anchors { fill: parent; leftMargin: Theme.sm; rightMargin: Theme.sm }
                            spacing: Theme.sm

                            Icon {
                                text: catItem.modelData.icon
                                color: catItem.selected ? Theme.accent : Theme.muted
                                fill: catItem.selected ? 1 : 0
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: catItem.modelData.label
                                color: catItem.selected ? Theme.accent : Theme.fg
                                font.weight: catItem.selected ? Font.Medium : Font.Normal
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                visible: catItem.modelData.key === "bar"
                                implicitWidth: badgeText.implicitWidth + Theme.sm
                                implicitHeight: 18
                                radius: height / 2
                                color: catItem.selected ? Theme.accent : Theme.tint(Theme.tintHover)

                                StyledText {
                                    id: badgeText
                                    anchors.centerIn: parent
                                    text: String(panel.totalActiveWidgets)
                                    color: catItem.selected ? Theme.onAccent : Theme.muted
                                    font.pixelSize: Theme.fontSizeSmall
                                }
                            }
                        }

                        StateLayer {
                            radius: catItem.radius
                            onClicked: panel.activeCategory = catItem.modelData.key
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    implicitHeight: shortcutCol.implicitHeight + 2 * Theme.sm
                    radius: Theme.radius
                    color: Theme.tint(Theme.tintIdle)

                    Column {
                        id: shortcutCol
                        x: Theme.sm
                        y: Theme.sm
                        width: parent.width - 2 * Theme.sm
                        spacing: 2

                        SectionLabel {
                            text: "Shortcut"
                        }

                        StyledText {
                            text: "Super + ,"
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                        }
                    }
                }
            }

            // Vertical divider
            Rectangle {
                id: splitDivider
                anchors {
                    left: categoryRail.right
                    leftMargin: Theme.md
                    top: parent.top
                    bottom: parent.bottom
                }
                width: 1
                color: Theme.tint(Theme.tintHover)
            }

            // Right scrollable content
            Flickable {
                id: contentScroll
                anchors {
                    left: splitDivider.right
                    leftMargin: Theme.md
                    right: parent.right
                    top: parent.top
                    bottom: parent.bottom
                }
                clip: true
                contentWidth: width
                contentHeight: contentColumn.implicitHeight + Theme.sm
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: contentColumn
                    width: contentScroll.width
                    spacing: Theme.md

                    // ==== Category: Bar ======================================
                    Column {
                        width: parent.width
                        spacing: Theme.md
                        visible: panel.activeCategory === "bar"

                        // Prominent Edit Bar (Drag & Drop) launcher card
                        Rectangle {
                            width: parent.width
                            implicitHeight: editBarCardRow.implicitHeight + 2 * Theme.md
                            radius: Theme.radius
                            color: Qt.alpha(Theme.accent, 0.12)
                            border.width: 1
                            border.color: Qt.alpha(Theme.accent, 0.45)

                            RowLayout {
                                id: editBarCardRow
                                x: Theme.md
                                y: Theme.md
                                width: parent.width - 2 * Theme.md
                                spacing: Theme.sm

                                Icon {
                                    text: Theme.icon.edit
                                    color: Theme.accent
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    Layout.fillHeight: false
                                    spacing: 2

                                    StyledText {
                                        Layout.fillWidth: true
                                        text: "Mode Edit Bar (Drag & Drop)"
                                        font.weight: Font.Medium
                                    }

                                    StyledText {
                                        Layout.fillWidth: true
                                        text: "Seret icon & spacer langsung ke Kiri, Tengah, atau Kanan."
                                        color: Theme.muted
                                        font.pixelSize: Theme.fontSizeSmall
                                        elide: Text.ElideRight
                                    }
                                }

                                TextButton {
                                    text: "Edit Bar"
                                    filled: true
                                    onClicked: panel.openBarEditor()
                                }
                            }
                        }

                        // Mini bar preview
                        Rectangle {
                            width: parent.width
                            implicitHeight: previewCardCol.implicitHeight + 2 * Theme.md
                            radius: Theme.radius
                            color: Theme.surface
                            border.width: 1
                            border.color: Theme.tint(Theme.tintHover)

                            Column {
                                id: previewCardCol
                                x: Theme.md
                                y: Theme.md
                                width: parent.width - 2 * Theme.md
                                spacing: Theme.sm

                                SectionLabel {
                                    text: "Live layout preview (click a zone to edit)"
                                }

                                Rectangle {
                                    width: parent.width
                                    height: 34
                                    radius: Theme.capsuleRadius
                                    color: Theme.bg
                                    border.width: 1
                                    border.color: Theme.tint(Theme.tintBorder)

                                    RowLayout {
                                        anchors { fill: parent; margins: 4 }
                                        spacing: 4

                                        Repeater {
                                            model: panel.zoneMeta

                                            Rectangle {
                                                id: previewZone

                                                required property var modelData
                                                readonly property bool selected: panel.activeZone === modelData.key
                                                readonly property var zoneIds: Settings.barLayout?.[modelData.key] ?? []

                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                Layout.preferredWidth: modelData.key === "right" ? 160 : 80
                                                radius: Theme.capsuleInnerRadius
                                                color: selected ? Theme.tint(Theme.tintSelected) : Theme.surface
                                                border.width: selected ? 1 : 0
                                                border.color: selected ? Theme.accent : "transparent"
                                                clip: true
                                                Behavior on color { CAnim {} }

                                                Row {
                                                    anchors.centerIn: parent
                                                    spacing: 3

                                                    Repeater {
                                                        model: previewZone.zoneIds

                                                        Icon {
                                                            required property string modelData
                                                            text: Settings.widgetMeta(modelData)?.icon ?? Theme.icon.widgets
                                                            color: previewZone.selected ? Theme.accent : Theme.muted
                                                            font.pixelSize: 13
                                                        }
                                                    }

                                                    StyledText {
                                                        visible: previewZone.zoneIds.length === 0
                                                        text: previewZone.modelData.shortLabel
                                                        color: Theme.muted
                                                        font.pixelSize: Theme.fontSizeSmall
                                                    }
                                                }

                                                StateLayer {
                                                    radius: previewZone.radius
                                                    onClicked: panel.activeZone = previewZone.modelData.key
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Appearance card
                        Rectangle {
                            width: parent.width
                            implicitHeight: appearanceCardCol.implicitHeight + 2 * Theme.md
                            radius: Theme.radius
                            color: Theme.surface
                            border.width: 1
                            border.color: Theme.tint(Theme.tintHover)

                            Column {
                                id: appearanceCardCol
                                x: Theme.md
                                y: Theme.md
                                width: parent.width - 2 * Theme.md
                                spacing: Theme.sm

                                SectionLabel {
                                    text: "Appearance"
                                }

                                RowLayout {
                                    width: parent.width
                                    spacing: Theme.sm

                                    StyledText {
                                        Layout.fillWidth: true
                                        text: "Position"
                                    }

                                    Segmented {
                                        options: panel.barPositions
                                        value: Settings.barPosition
                                        onChanged: value => Settings.setBarPosition(value)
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
                                            text: `${panel.sliderBarHeight} px`
                                            color: Theme.muted
                                            font.pixelSize: Theme.fontSizeSmall
                                        }
                                    }

                                    Slider {
                                        width: parent.width
                                        value: (panel.sliderBarHeight - panel.minBarHeight) / (panel.maxBarHeight - panel.minBarHeight)
                                        onMoved: v => {
                                            panel.sliderBarHeight = Math.round(panel.minBarHeight + v * (panel.maxBarHeight - panel.minBarHeight))
                                            heightDebounce.restart()
                                        }
                                    }
                                }

                                ToggleRow {
                                    title: "24-hour clock"
                                    subtitle: "Show time as 14:30 instead of 02:30 PM"
                                    checked: Settings.clockFormat24h
                                    onToggled: Settings.setClockFormat24h(!Settings.clockFormat24h)
                                }
                            }
                        }

                        // Customize widgets card (KDE Plasma-style)
                        Rectangle {
                            width: parent.width
                            implicitHeight: widgetsCardCol.implicitHeight + 2 * Theme.md
                            radius: Theme.radius
                            color: Theme.surface
                            border.width: 1
                            border.color: Theme.tint(Theme.tintHover)

                            Column {
                                id: widgetsCardCol
                                x: Theme.md
                                y: Theme.md
                                width: parent.width - 2 * Theme.md
                                spacing: Theme.sm

                                RowLayout {
                                    width: parent.width
                                    spacing: Theme.sm

                                    StyledText {
                                        Layout.fillWidth: true
                                        text: "Bar widgets"
                                        font.weight: Font.Medium
                                    }

                                    TextButton {
                                        text: "Reset layout"
                                        onClicked: Settings.resetBarLayout()
                                    }
                                }

                                Segmented {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    options: panel.zoneOptions
                                    value: panel.activeZone
                                    onChanged: value => panel.activeZone = value
                                }

                                RowLayout {
                                    width: parent.width
                                    spacing: Theme.xs

                                    TextButton {
                                        Layout.fillWidth: true
                                        text: "+ Fixed Spacer"
                                        onClicked: Settings.addWidget("spacer", panel.activeZone)
                                    }

                                    TextButton {
                                        Layout.fillWidth: true
                                        text: "+ Expanding Spacer"
                                        onClicked: Settings.addWidget("flex", panel.activeZone)
                                    }
                                }

                                Column {
                                    width: parent.width
                                    spacing: Theme.xs

                                    Repeater {
                                        model: panel.activeZoneWidgets

                                        Rectangle {
                                            id: widgetRow

                                            required property string modelData
                                            required property int index
                                            readonly property bool isFixed: Settings.isFixedSpacer(modelData)
                                            readonly property var meta: Settings.widgetMeta(modelData) ?? ({
                                                id: modelData,
                                                label: modelData,
                                                description: "",
                                                icon: Theme.icon.widgets
                                            })
                                            readonly property bool canMoveUp: index > 0
                                            readonly property bool canMoveDown: index < panel.activeZoneWidgets.length - 1

                                            width: parent.width
                                            implicitHeight: rowContent.implicitHeight + 2 * Theme.sm
                                            radius: Theme.radius
                                            color: Theme.tint(Theme.tintIdle)
                                            border.width: 1
                                            border.color: Theme.tint(Theme.tintHover)

                                            RowLayout {
                                                id: rowContent
                                                x: Theme.sm
                                                y: Theme.sm
                                                width: parent.width - 2 * Theme.sm
                                                spacing: Theme.xs

                                                Icon {
                                                    text: widgetRow.meta.icon
                                                    color: widgetRow.isFixed ? Theme.secondary : Theme.accent
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    Layout.minimumWidth: 0
                                                    Layout.fillHeight: false
                                                    spacing: 0

                                                    StyledText {
                                                        Layout.fillWidth: true
                                                        text: widgetRow.meta.label
                                                        font.weight: Font.Medium
                                                        elide: Text.ElideRight
                                                    }

                                                    StyledText {
                                                        Layout.fillWidth: true
                                                        visible: widgetRow.meta.description !== ""
                                                        text: widgetRow.meta.description
                                                        color: Theme.muted
                                                        font.pixelSize: Theme.fontSizeSmall
                                                        elide: Text.ElideRight
                                                    }
                                                }

                                                Rectangle {
                                                    visible: widgetRow.isFixed
                                                    implicitWidth: spacerSizeLabel.implicitWidth + 10
                                                    implicitHeight: 22
                                                    radius: Theme.capsuleInnerRadius
                                                    color: Qt.alpha(Theme.secondary, 0.18)
                                                    border.width: 1
                                                    border.color: Qt.alpha(Theme.secondary, 0.45)

                                                    StyledText {
                                                        id: spacerSizeLabel
                                                        anchors.centerIn: parent
                                                        text: Settings.spacerWidth(widgetRow.modelData) + "px"
                                                        color: Theme.secondary
                                                        font.pixelSize: Theme.fontSizeSmall
                                                        font.weight: Font.Medium
                                                    }

                                                    StateLayer {
                                                        radius: parent.radius
                                                        onClicked: Settings.cycleSpacerWidth(widgetRow.modelData)
                                                    }
                                                }

                                                Row {
                                                    spacing: 2

                                                    ZoneChip {
                                                        label: "L"
                                                        selected: panel.activeZone === "left"
                                                        onClicked: Settings.moveWidgetToZone(widgetRow.modelData, "left")
                                                    }
                                                    ZoneChip {
                                                        label: "C"
                                                        selected: panel.activeZone === "center"
                                                        onClicked: Settings.moveWidgetToZone(widgetRow.modelData, "center")
                                                    }
                                                    ZoneChip {
                                                        label: "R"
                                                        selected: panel.activeZone === "right"
                                                        onClicked: Settings.moveWidgetToZone(widgetRow.modelData, "right")
                                                    }
                                                }

                                                IconButton {
                                                    icon: Theme.icon.collapse
                                                    enabled: widgetRow.canMoveUp
                                                    opacity: widgetRow.canMoveUp ? 1 : Theme.dimmed * 0.6
                                                    onClicked: Settings.moveWidget(panel.activeZone, widgetRow.index, widgetRow.index - 1)
                                                }

                                                IconButton {
                                                    icon: Theme.icon.expand
                                                    enabled: widgetRow.canMoveDown
                                                    opacity: widgetRow.canMoveDown ? 1 : Theme.dimmed * 0.6
                                                    onClicked: Settings.moveWidget(panel.activeZone, widgetRow.index, widgetRow.index + 1)
                                                }

                                                IconButton {
                                                    icon: Theme.icon.trash
                                                    iconColor: Theme.danger
                                                    onClicked: Settings.removeWidget(widgetRow.modelData)
                                                }
                                            }
                                        }
                                    }

                                    StyledText {
                                        visible: panel.activeZoneWidgets.length === 0
                                        width: parent.width
                                        topPadding: Theme.sm
                                        bottomPadding: Theme.sm
                                        horizontalAlignment: Text.AlignHCenter
                                        text: `No widgets in ${panel.activeZoneLabel}. Add one below.`
                                        color: Theme.muted
                                        font.pixelSize: Theme.fontSizeSmall
                                    }
                                }
                            }
                        }

                        // Add widgets catalog card
                        Rectangle {
                            width: parent.width
                            implicitHeight: catalogCardCol.implicitHeight + 2 * Theme.md
                            radius: Theme.radius
                            color: Theme.surface
                            border.width: 1
                            border.color: Theme.tint(Theme.tintHover)

                            Column {
                                id: catalogCardCol
                                x: Theme.md
                                y: Theme.md
                                width: parent.width - 2 * Theme.md
                                spacing: Theme.sm

                                StyledText {
                                    text: `Add widgets to ${panel.activeZoneLabel}`
                                    font.weight: Font.Medium
                                }

                                TextField {
                                    id: widgetFilter
                                    width: parent.width
                                    icon: Theme.icon.search
                                    placeholder: "Filter available widgets..."
                                    catchEscape: true
                                    onEscaped: text = ""
                                }

                                Column {
                                    width: parent.width
                                    spacing: Theme.xs

                                    Repeater {
                                        model: panel.availableWidgets

                                        Rectangle {
                                            id: addRow

                                            required property var modelData

                                            width: parent.width
                                            implicitHeight: addContent.implicitHeight + 2 * Theme.sm
                                            radius: Theme.radius
                                            color: Theme.tint(Theme.tintIdle)
                                            border.width: 1
                                            border.color: Theme.tint(Theme.tintHover)

                                            RowLayout {
                                                id: addContent
                                                x: Theme.sm
                                                y: Theme.sm
                                                width: parent.width - 2 * Theme.sm
                                                spacing: Theme.sm

                                                Icon {
                                                    text: addRow.modelData.icon
                                                    color: Theme.secondary
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    Layout.minimumWidth: 0
                                                    Layout.fillHeight: false
                                                    spacing: 0

                                                    StyledText {
                                                        Layout.fillWidth: true
                                                        text: addRow.modelData.label
                                                        font.weight: Font.Medium
                                                        elide: Text.ElideRight
                                                    }

                                                    StyledText {
                                                        Layout.fillWidth: true
                                                        text: addRow.modelData.description
                                                        color: Theme.muted
                                                        font.pixelSize: Theme.fontSizeSmall
                                                        elide: Text.ElideRight
                                                    }
                                                }

                                                TextButton {
                                                    text: "Add"
                                                    onClicked: Settings.addWidget(addRow.modelData.id, panel.activeZone)
                                                }
                                            }
                                        }
                                    }

                                    StyledText {
                                        visible: panel.availableWidgets.length === 0
                                        width: parent.width
                                        topPadding: Theme.sm
                                        bottomPadding: Theme.sm
                                        horizontalAlignment: Text.AlignHCenter
                                        text: (widgetFilter?.text ?? "").trim() === ""
                                            ? "All widgets are already on the bar."
                                            : "No matching widgets found."
                                        color: Theme.muted
                                        font.pixelSize: Theme.fontSizeSmall
                                    }
                                }
                            }
                        }
                    }

                    // ==== Category: Wallpaper ================================
                    Column {
                        width: parent.width
                        spacing: Theme.md
                        visible: panel.activeCategory === "wallpaper"

                        Rectangle {
                            width: parent.width
                            implicitHeight: wallpaperPreviewCardCol.implicitHeight + 2 * Theme.md
                            radius: Theme.radius
                            color: Theme.surface
                            border.width: 1
                            border.color: Theme.tint(Theme.tintHover)

                            Column {
                                id: wallpaperPreviewCardCol
                                x: Theme.md
                                y: Theme.md
                                width: parent.width - 2 * Theme.md
                                spacing: Theme.sm

                                SectionLabel {
                                    text: "Current preview"
                                }

                                ClippingRectangle {
                                    width: parent.width
                                    height: 180
                                    radius: Theme.radius
                                    color: Theme.bg
                                    border.width: 1
                                    border.color: Theme.tint(Theme.tintBorder)

                                    Image {
                                        id: previewImage
                                        anchors.fill: parent
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        cache: false
                                        source: panel.visible && panel.activeCategory === "wallpaper" && panel.effectiveWallpaperPath !== ""
                                            ? "file://" + panel.effectiveWallpaperPath
                                            : ""
                                    }

                                    Column {
                                        anchors.centerIn: parent
                                        visible: previewImage.status !== Image.Ready
                                        spacing: Theme.xs

                                        Icon {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: Theme.icon.wallpaper
                                            color: Theme.muted
                                            font.pixelSize: 28
                                        }

                                        StyledText {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: panel.effectiveWallpaperPath === ""
                                                ? "No wallpaper selected"
                                                : "Preview unavailable"
                                            color: Theme.muted
                                            font.pixelSize: Theme.fontSizeSmall
                                        }
                                    }

                                    Rectangle {
                                        visible: panel.wallpaperFileName !== ""
                                        anchors {
                                            left: parent.left
                                            bottom: parent.bottom
                                            margins: Theme.sm
                                        }
                                        implicitWidth: Math.min(parent.width - 2 * Theme.sm, fileNameLabel.implicitWidth + 2 * Theme.sm)
                                        implicitHeight: fileNameLabel.implicitHeight + Theme.xs * 2
                                        radius: height / 2
                                        color: Qt.alpha(Theme.bg, 0.8)

                                        StyledText {
                                            id: fileNameLabel
                                            anchors {
                                                verticalCenter: parent.verticalCenter
                                                left: parent.left
                                                right: parent.right
                                                leftMargin: Theme.sm
                                                rightMargin: Theme.sm
                                            }
                                            text: panel.wallpaperFileName
                                            font.pixelSize: Theme.fontSizeSmall
                                            elide: Text.ElideMiddle
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            width: parent.width
                            implicitHeight: wallpaperSettingsCardCol.implicitHeight + 2 * Theme.md
                            radius: Theme.radius
                            color: Theme.surface
                            border.width: 1
                            border.color: Theme.tint(Theme.tintHover)

                            Column {
                                id: wallpaperSettingsCardCol
                                x: Theme.md
                                y: Theme.md
                                width: parent.width - 2 * Theme.md
                                spacing: Theme.sm

                                SectionLabel {
                                    text: "Wallpaper settings"
                                }

                                RowLayout {
                                    width: parent.width
                                    spacing: Theme.sm

                                    TextField {
                                        id: wallpaperInput
                                        Layout.fillWidth: true
                                        icon: Theme.icon.wallpaper
                                        placeholder: "/path/to/wallpaper.png"
                                        catchEscape: true
                                        onAccepted: panel.applySettings()
                                        onEscaped: text = Settings.wallpaperPath !== "" ? Settings.wallpaperPath : panel.cachedWallpaperPath
                                    }

                                    TextButton {
                                        text: "Pick"
                                        onClicked: panel.bar.openPanel = "wallpapers"
                                    }
                                }

                                ToggleRow {
                                    title: "Live wallpaper"
                                    subtitle: "Cycle theme backgrounds every 30s"
                                    checked: panel.draftLiveWallpaper
                                    onToggled: panel.draftLiveWallpaper = !panel.draftLiveWallpaper
                                }
                            }
                        }

                        Rectangle {
                            width: parent.width
                            implicitHeight: quickPickersCardCol.implicitHeight + 2 * Theme.md
                            radius: Theme.radius
                            color: Theme.surface
                            border.width: 1
                            border.color: Theme.tint(Theme.tintHover)

                            Column {
                                id: quickPickersCardCol
                                x: Theme.md
                                y: Theme.md
                                width: parent.width - 2 * Theme.md
                                spacing: Theme.sm

                                SectionLabel {
                                    text: "Quick pickers"
                                }

                                ListRow {
                                    width: parent.width
                                    icon: Theme.icon.wallpaper
                                    title: "Wallpaper Picker"
                                    subtitle: "Browse & add wallpapers"
                                    onClicked: panel.bar.openPanel = "wallpapers"
                                }

                                ListRow {
                                    width: parent.width
                                    icon: Theme.icon.palette
                                    title: "Theme Picker"
                                    subtitle: "Switch HyprSimple color themes"
                                    onClicked: panel.bar.openPanel = "themes"
                                }
                            }
                        }
                    }

                    // ==== Category: System ===================================
                    Column {
                        width: parent.width
                        spacing: Theme.md
                        visible: panel.activeCategory === "system"

                        Rectangle {
                            width: parent.width
                            implicitHeight: systemActionsCardCol.implicitHeight + 2 * Theme.md
                            radius: Theme.radius
                            color: Theme.surface
                            border.width: 1
                            border.color: Theme.tint(Theme.tintHover)

                            Column {
                                id: systemActionsCardCol
                                x: Theme.md
                                y: Theme.md
                                width: parent.width - 2 * Theme.md
                                spacing: Theme.sm

                                SectionLabel {
                                    text: "Hyprland & Bar"
                                }

                                ListRow {
                                    width: parent.width
                                    icon: Theme.icon.refresh
                                    title: "Reload Hyprland"
                                    subtitle: "hyprctl reload"
                                    onClicked: Settings.reloadHyprland()
                                }

                                ListRow {
                                    width: parent.width
                                    icon: Theme.icon.restart
                                    title: "Restart Quickshell Bar"
                                    subtitle: "hyprsimple-restart-bar.sh --if-running"
                                    onClicked: {
                                        panel.dismiss()
                                        Quickshell.execDetached([
                                            Quickshell.env("HOME") + "/.local/bin/hyprsimple-restart-bar.sh",
                                            "--if-running"
                                        ])
                                    }
                                }

                                ListRow {
                                    width: parent.width
                                    icon: Theme.icon.keyboard
                                    title: "Show Keybindings"
                                    subtitle: "Open keybindings viewer"
                                    onClicked: panel.bar.openPanel = "keybinds"
                                }
                            }
                        }

                        Rectangle {
                            width: parent.width
                            implicitHeight: storageCardCol.implicitHeight + 2 * Theme.md
                            radius: Theme.radius
                            color: Theme.surface
                            border.width: 1
                            border.color: Theme.tint(Theme.tintHover)

                            Column {
                                id: storageCardCol
                                x: Theme.md
                                y: Theme.md
                                width: parent.width - 2 * Theme.md
                                spacing: Theme.sm

                                SectionLabel {
                                    text: "Settings storage"
                                }

                                Column {
                                    width: parent.width
                                    spacing: 2

                                    StyledText {
                                        text: "Config file"
                                        color: Theme.muted
                                        font.pixelSize: Theme.fontSizeSmall
                                    }

                                    StyledText {
                                        width: parent.width
                                        text: Settings.path
                                        wrapMode: Text.WrapAnywhere
                                        font.pixelSize: Theme.fontSizeSmall
                                    }
                                }

                                RowLayout {
                                    width: parent.width
                                    spacing: Theme.xs

                                    Icon {
                                        text: Theme.icon.check
                                        color: Theme.accent
                                    }

                                    StyledText {
                                        Layout.fillWidth: true
                                        text: "Live sync enabled via FileView"
                                        color: Theme.muted
                                        font.pixelSize: Theme.fontSizeSmall
                                    }
                                }

                                Rectangle {
                                    width: parent.width
                                    height: 1
                                    color: Theme.tint(Theme.tintHover)
                                }

                                RowLayout {
                                    width: parent.width
                                    spacing: Theme.sm

                                    Column {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        spacing: 2

                                        SectionLabel { text: "Position" }
                                        StyledText {
                                            text: Settings.barPosition === "bottom" ? "Bottom" : "Top"
                                            font.weight: Font.Medium
                                        }
                                    }

                                    Column {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        spacing: 2

                                        SectionLabel { text: "Height" }
                                        StyledText {
                                            text: `${Settings.barHeight} px`
                                            font.weight: Font.Medium
                                        }
                                    }

                                    Column {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        spacing: 2

                                        SectionLabel { text: "Active widgets" }
                                        StyledText {
                                            text: String(panel.totalActiveWidgets)
                                            font.weight: Font.Medium
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ---- Footer ---------------------------------------------------------
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 1
            color: Theme.tint(Theme.tintHover)
        }

        StyledText {
            visible: panel.statusMessage !== ""
            Layout.fillWidth: true
            Layout.fillHeight: false
            text: panel.statusMessage
            color: panel.statusError ? Theme.danger : Theme.accent
            font.pixelSize: Theme.fontSizeSmall
            wrapMode: Text.WordWrap
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            spacing: Theme.sm

            TextButton {
                text: panel.resetArmed ? "Confirm reset?" : "Reset"
                onClicked: panel.triggerReset()
            }

            Item { Layout.fillWidth: true }

            TextButton {
                text: "Reload Hyprland"
                onClicked: Settings.reloadHyprland()
            }

            TextButton {
                text: "Apply"
                filled: true
                onClicked: panel.applySettings()
            }
        }
    }
}
