import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.components
import qs.system

// Single-window KDE Plasma-style bar editor overlay.
// Keeps the interactive bar strip and icon/spacer catalog in one PanelWindow so
// Wayland pointer grabs stay intact during catalog-to-bar and bar-to-bar drags.
PanelWindow {
    id: editor

    required property var bar

    readonly property bool onBottom: Settings.barPosition === "bottom"
    readonly property bool screenMatches: Settings.editScreenName === (bar.screen?.name ?? "")
    readonly property bool anyScreenMatches: {
        const screens = Quickshell.screens
        for (let i = 0; i < screens.length; i++) {
            if (screens[i].name === Settings.editScreenName) return true
        }
        return false
    }
    readonly property bool activeOnThisScreen: Settings.editMode
        && (screenMatches || (!anyScreenMatches && bar.screen === Quickshell.screens[0]))

    // Active drag-and-drop state tracked in editorRoot coordinates.
    property bool dragging: false
    property var dragPayload: null
    property real dragX: 0
    property real dragY: 0
    property string hoverZone: ""
    property int hoverIndex: -1
    property real indicatorX: 0

    // Catalog filter state.
    property string catalogTab: "all"

    readonly property var barPositions: [
        { value: "top", label: "Top" },
        { value: "bottom", label: "Bottom" }
    ]

    readonly property var catalogTabs: [
        { value: "all", label: "Semua" },
        { value: "available", label: "Tersedia" },
        { value: "active", label: "Di Bar" }
    ]

    readonly property var filteredCatalog: {
        const q = (catalogFilter?.text ?? "").trim().toLowerCase()
        return Settings.barWidgets.filter(w => {
            const onBar = Settings.hasWidget(w.id)
            if (editor.catalogTab === "available" && onBar) return false
            if (editor.catalogTab === "active" && !onBar) return false
            if (q === "") return true
            return w.label.toLowerCase().includes(q)
                || w.description.toLowerCase().includes(q)
                || w.id.toLowerCase().includes(q)
        })
    }

    function zoneDisplayName(zone) {
        if (zone === "left") return "Kiri"
        if (zone === "center") return "Tengah"
        if (zone === "right") return "Kanan"
        return ""
    }

    function rowForZone(zone) {
        if (zone === "left") return leftZoneRow
        if (zone === "center") return centerZoneRow
        if (zone === "right") return rightZoneRow
        return null
    }

    function boxForZone(zone) {
        if (zone === "left") return leftDropBox
        if (zone === "center") return centerDropBox
        if (zone === "right") return rightDropBox
        return null
    }

    function beginDrag(payload, px, py) {
        dragPayload = payload
        dragX = px
        dragY = py
        dragging = true
        updateHover(px, py)
    }

    function updateDrag(px, py) {
        if (!dragging) return
        dragX = px
        dragY = py
        updateHover(px, py)
    }

    function updateHover(px, py) {
        const bandTop = editor.onBottom ? barStrip.y - 52 : barStrip.y - 28
        const bandBottom = editor.onBottom ? barStrip.y + barStrip.height + 28 : barStrip.y + barStrip.height + 52

        if (py >= bandTop && py <= bandBottom) {
            let zone = "right"
            if (px >= centerDropBox.x - 6 && px <= centerDropBox.x + centerDropBox.width + 6) {
                zone = "center"
            } else if (px < barStrip.width / 2) {
                zone = "left"
            }
            hoverZone = zone

            const row = rowForZone(zone)
            const box = boxForZone(zone)
            const rep = row ? row.repeaterItem : null
            const count = rep ? rep.count : 0
            let idx = count
            let indX = box ? box.x + box.width / 2 : px

            if (count > 0) {
                let found = false
                for (let i = 0; i < count; i++) {
                    const item = rep.itemAt(i)
                    if (!item) continue
                    const leftPt = item.mapToItem(barStrip, 0, 0)
                    const midX = leftPt.x + item.width / 2
                    if (px < midX) {
                        idx = i
                        indX = leftPt.x - 4
                        found = true
                        break
                    }
                }
                if (!found) {
                    const lastItem = rep.itemAt(count - 1)
                    if (lastItem) {
                        const lastRight = lastItem.mapToItem(barStrip, lastItem.width, 0)
                        indX = lastRight.x + 2
                    }
                }
            } else if (box) {
                indX = zone === "left" ? box.x + 12
                    : zone === "right" ? box.x + box.width - 12
                    : box.x + box.width / 2
            }

            hoverIndex = idx
            indicatorX = Math.max(Theme.barInset, Math.min(barStrip.width - Theme.barInset - 4, indX))
        } else {
            hoverZone = (dragPayload && dragPayload.source === "bar") ? "remove" : ""
            hoverIndex = -1
        }
    }

    function finishDrag() {
        const payload = dragPayload
        const zone = hoverZone
        const idx = hoverIndex
        cancelDrag()
        if (!payload) return
        if (zone === "remove" && payload.source === "bar") {
            Settings.removeWidget(payload.widgetId)
            return
        }
        if (zone === "left" || zone === "center" || zone === "right") {
            if (payload.source === "bar") {
                Settings.moveBarItem(payload.fromZone, payload.fromIndex, zone, idx)
            } else {
                Settings.insertWidgetAt(payload.widgetId, zone, idx)
            }
        }
    }

    function cancelDrag() {
        dragging = false
        dragPayload = null
        hoverZone = ""
        hoverIndex = -1
    }

    onActiveOnThisScreenChanged: {
        cancelDrag()
        if (activeOnThisScreen) {
            if (catalogFilter) catalogFilter.text = ""
            catalogTab = "all"
            Qt.callLater(() => editorRoot.forceActiveFocus())
        }
    }

    screen: bar.screen
    visible: activeOnThisScreen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-panel"
    WlrLayershell.keyboardFocus: activeOnThisScreen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    component MiniActionChip: Rectangle {
        id: miniChip

        property string label
        property bool accent: false
        property bool danger: false
        signal clicked()

        implicitWidth: Math.max(22, miniLabel.implicitWidth + 10)
        implicitHeight: 22
        radius: Theme.capsuleInnerRadius
        color: danger ? Qt.alpha(Theme.danger, 0.16)
            : accent ? Qt.alpha(Theme.accent, 0.18)
            : Theme.tint(Theme.tintHover)
        border.width: 1
        border.color: danger ? Qt.alpha(Theme.danger, 0.45)
            : accent ? Qt.alpha(Theme.accent, 0.5)
            : Theme.tint(Theme.tintBorder)

        StyledText {
            id: miniLabel
            anchors.centerIn: parent
            text: miniChip.label
            color: miniChip.danger ? Theme.danger : miniChip.accent ? Theme.accent : Theme.fg
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Medium
        }

        StateLayer {
            radius: miniChip.radius
            onClicked: miniChip.clicked()
        }
    }

    component EditableZone: Row {
        id: zoneRow

        required property string zone
        property real availableWidth: 0
        readonly property alias repeaterItem: rowRepeater
        readonly property var widgetIds: Settings.barLayout?.[zone] ?? []
        readonly property int flexCount: widgetIds.filter(id => Settings.isFlexSpacer(id)).length

        readonly property real nonFlexSum: {
            let total = 0
            for (let i = 0; i < rowRepeater.count; i++) {
                const it = rowRepeater.itemAt(i)
                if (!it || it.isFlex) continue
                total += it.chipBaseWidth
            }
            return total
        }

        readonly property real baseWidth: {
            let total = 0
            for (let i = 0; i < rowRepeater.count; i++) {
                const it = rowRepeater.itemAt(i)
                if (!it) continue
                total += it.chipBaseWidth
            }
            return total + Math.max(0, rowRepeater.count - 1) * spacing
        }

        readonly property real flexUnit: {
            if (flexCount <= 0) return 0
            const gaps = Math.max(0, widgetIds.length - 1) * spacing
            const rem = availableWidth - nonFlexSum - gaps
            return Math.max(74, rem / flexCount)
        }

        spacing: 4

        Repeater {
            id: rowRepeater
            model: zoneRow.widgetIds

            Rectangle {
                id: chip

                required property string modelData
                required property int index
                readonly property bool isFixed: Settings.isFixedSpacer(modelData)
                readonly property bool isFlex: Settings.isFlexSpacer(modelData)
                readonly property var meta: Settings.widgetMeta(modelData) ?? ({
                    id: modelData,
                    label: modelData,
                    icon: Theme.icon.widgets
                })
                readonly property real chipBaseWidth: isFlex ? 74
                    : isFixed ? Math.max(68, Settings.spacerWidth(modelData) + 34)
                    : chipContent.implicitWidth + 12

                width: isFlex ? Math.max(74, zoneRow.flexUnit) : chipBaseWidth
                height: Math.min(34, Math.max(28, barStrip.height - 16))
                radius: Theme.capsuleRadius
                color: isFlex ? Qt.alpha(Theme.accent, 0.16)
                    : isFixed ? Qt.alpha(Theme.secondary, 0.16)
                    : Theme.surface
                border.width: 1
                border.color: isFlex ? Qt.alpha(Theme.accent, 0.85)
                    : isFixed ? Qt.alpha(Theme.secondary, 0.75)
                    : Theme.tint(Theme.tintBorder)
                opacity: (editor.dragging && editor.dragPayload?.source === "bar" && editor.dragPayload?.widgetId === modelData) ? 0.32 : 1
                clip: true

                Behavior on opacity { Anim {} }

                MouseArea {
                    id: dragArea
                    anchors.fill: parent
                    preventStealing: true
                    cursorShape: editor.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                    property real startX: 0
                    property real startY: 0
                    property bool started: false

                    onPressed: mouse => {
                        const pt = dragArea.mapToItem(editorRoot, mouse.x, mouse.y)
                        startX = pt.x
                        startY = pt.y
                        started = false
                    }
                    onPositionChanged: mouse => {
                        if (!pressed) return
                        const pt = dragArea.mapToItem(editorRoot, mouse.x, mouse.y)
                        if (!started) {
                            if (Math.abs(pt.x - startX) + Math.abs(pt.y - startY) < 5) return
                            started = true
                            editor.beginDrag({
                                source: "bar",
                                widgetId: chip.modelData,
                                fromZone: zoneRow.zone,
                                fromIndex: chip.index,
                                label: chip.isFlex ? "Fill Spacer"
                                    : chip.isFixed ? Settings.spacerWidth(chip.modelData) + "px"
                                    : chip.meta.label,
                                icon: chip.meta.icon
                            }, pt.x, pt.y)
                        } else {
                            editor.updateDrag(pt.x, pt.y)
                        }
                    }
                    onReleased: {
                        if (started) {
                            started = false
                            editor.finishDrag()
                        }
                    }
                    onCanceled: {
                        if (started) {
                            started = false
                            editor.cancelDrag()
                        }
                    }
                }

                // Content inside regular widget chip
                Row {
                    id: chipContent
                    visible: !chip.isFixed && !chip.isFlex
                    anchors.centerIn: parent
                    spacing: 4

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        text: chip.meta.icon
                        color: Theme.accent
                        font.pixelSize: 15
                    }

                    Item {
                        width: 18
                        height: 18
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            anchors.fill: parent
                            radius: height / 2
                            color: removeHover.containsMouse ? Qt.alpha(Theme.danger, 0.22) : Theme.tint(Theme.tintHover)
                        }

                        Icon {
                            anchors.centerIn: parent
                            text: Theme.icon.close
                            color: removeHover.containsMouse ? Theme.danger : Theme.muted
                            font.pixelSize: 12
                        }

                        MouseArea {
                            id: removeHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Settings.removeWidget(chip.modelData)
                        }
                    }
                }

                // Content inside fixed spacer chip
                Row {
                    visible: chip.isFixed
                    anchors.centerIn: parent
                    spacing: 4

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        implicitWidth: sizeText.implicitWidth + 8
                        implicitHeight: 20
                        radius: Theme.capsuleInnerRadius
                        color: sizeArea.containsMouse ? Qt.alpha(Theme.secondary, 0.34) : Qt.alpha(Theme.secondary, 0.2)

                        StyledText {
                            id: sizeText
                            anchors.centerIn: parent
                            text: Settings.spacerWidth(chip.modelData) + "px"
                            color: Theme.secondary
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                        }

                        MouseArea {
                            id: sizeArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Settings.cycleSpacerWidth(chip.modelData)
                        }
                    }

                    Item {
                        width: 18
                        height: 18
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            anchors.fill: parent
                            radius: height / 2
                            color: fixedDelArea.containsMouse ? Qt.alpha(Theme.danger, 0.22) : Theme.tint(Theme.tintHover)
                        }

                        Icon {
                            anchors.centerIn: parent
                            text: Theme.icon.close
                            color: fixedDelArea.containsMouse ? Theme.danger : Theme.muted
                            font.pixelSize: 12
                        }

                        MouseArea {
                            id: fixedDelArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Settings.removeWidget(chip.modelData)
                        }
                    }
                }

                // Content inside expanding spacer chip
                Row {
                    visible: chip.isFlex
                    anchors.centerIn: parent
                    spacing: 4

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Theme.icon.spacerFlex
                        color: Theme.accent
                        font.pixelSize: 14
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Fill"
                        color: Theme.accent
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                    }

                    Item {
                        width: 18
                        height: 18
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            anchors.fill: parent
                            radius: height / 2
                            color: flexDelArea.containsMouse ? Qt.alpha(Theme.danger, 0.22) : Theme.tint(Theme.tintHover)
                        }

                        Icon {
                            anchors.centerIn: parent
                            text: Theme.icon.close
                            color: flexDelArea.containsMouse ? Theme.danger : Theme.muted
                            font.pixelSize: 12
                        }

                        MouseArea {
                            id: flexDelArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Settings.removeWidget(chip.modelData)
                        }
                    }
                }
            }
        }
    }

    Item {
        id: editorRoot
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Settings.stopEditBar()

        // Dimmed desktop backdrop during Edit Bar mode
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(Theme.bg, 0.48)
        }

        // Trash hint pill when dragging a bar item outside the strip
        Rectangle {
            visible: editor.dragging && editor.dragPayload?.source === "bar" && editor.hoverZone === "remove"
            anchors.horizontalCenter: parent.horizontalCenter
            y: editor.onBottom ? barStrip.y - 44 : barStrip.y + barStrip.height + 12
            implicitWidth: trashHintRow.implicitWidth + 24
            implicitHeight: 30
            radius: height / 2
            color: Qt.alpha(Theme.danger, 0.92)
            z: 20

            Row {
                id: trashHintRow
                anchors.centerIn: parent
                spacing: 6

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Theme.icon.trash
                    color: Theme.onAccent
                    font.pixelSize: 15
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Lepas untuk menghapus dari bar"
                    color: Theme.onAccent
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                }
            }
        }

        // ---- Interactive Bar Edit Strip -------------------------------------
        Rectangle {
            id: barStrip
            x: 0
            y: editor.onBottom ? parent.height - height : 0
            width: parent.width
            height: Math.max(Settings.barHeight + 14, 50)
            color: Theme.bg
            z: 10

            // Accent edge border separating edit strip from desktop
            Rectangle {
                x: 0
                y: editor.onBottom ? 0 : parent.height - height
                width: parent.width
                height: 2
                color: Theme.accent
            }

            // Center drop zone (anchored dead-center and always visible even when empty)
            Rectangle {
                id: centerDropBox
                anchors.horizontalCenter: parent.horizontalCenter
                y: 5
                height: parent.height - 10
                width: Math.min(barStrip.width * 0.44, Math.max(186, centerZoneRow.baseWidth + 28))
                radius: Theme.capsuleRadius
                color: editor.hoverZone === "center" ? Theme.tint(Theme.tintSelected) : Theme.tint(Theme.tintIdle)
                border.width: editor.hoverZone === "center" ? 2 : 1
                border.color: editor.hoverZone === "center" ? Theme.accent : Theme.tint(Theme.tintBorder)
                clip: true
                Behavior on color { CAnim {} }

                EditableZone {
                    id: centerZoneRow
                    zone: "center"
                    anchors.centerIn: parent
                    availableWidth: Math.max(0, centerDropBox.width - 20)
                }

                StyledText {
                    anchors.centerIn: parent
                    visible: (Settings.barLayout?.center?.length ?? 0) === 0
                    text: "Tengah — Drop icon di sini"
                    color: editor.hoverZone === "center" ? Theme.accent : Theme.muted
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                }
            }

            // Left drop zone
            Rectangle {
                id: leftDropBox
                x: Theme.barInset
                y: 5
                height: parent.height - 10
                width: Math.max(60, centerDropBox.x - Theme.sm - Theme.barInset)
                radius: Theme.capsuleRadius
                color: editor.hoverZone === "left" ? Theme.tint(Theme.tintSelected) : Theme.tint(Theme.tintIdle)
                border.width: editor.hoverZone === "left" ? 2 : 1
                border.color: editor.hoverZone === "left" ? Theme.accent : Theme.tint(Theme.tintBorder)
                clip: true
                Behavior on color { CAnim {} }

                EditableZone {
                    id: leftZoneRow
                    zone: "left"
                    anchors {
                        left: parent.left
                        leftMargin: 8
                        verticalCenter: parent.verticalCenter
                    }
                    availableWidth: Math.max(0, leftDropBox.width - 16)
                }

                StyledText {
                    anchors.centerIn: parent
                    visible: (Settings.barLayout?.left?.length ?? 0) === 0
                    text: "Kiri"
                    color: editor.hoverZone === "left" ? Theme.accent : Theme.muted
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                }
            }

            // Right drop zone
            Rectangle {
                id: rightDropBox
                x: centerDropBox.x + centerDropBox.width + Theme.sm
                y: 5
                height: parent.height - 10
                width: Math.max(60, barStrip.width - Theme.barInset - x)
                radius: Theme.capsuleRadius
                color: editor.hoverZone === "right" ? Theme.tint(Theme.tintSelected) : Theme.tint(Theme.tintIdle)
                border.width: editor.hoverZone === "right" ? 2 : 1
                border.color: editor.hoverZone === "right" ? Theme.accent : Theme.tint(Theme.tintBorder)
                clip: true
                Behavior on color { CAnim {} }

                EditableZone {
                    id: rightZoneRow
                    zone: "right"
                    anchors {
                        right: parent.right
                        rightMargin: 8
                        verticalCenter: parent.verticalCenter
                    }
                    availableWidth: Math.max(0, rightDropBox.width - 16)
                }

                StyledText {
                    anchors.centerIn: parent
                    visible: (Settings.barLayout?.right?.length ?? 0) === 0
                    text: "Kanan"
                    color: editor.hoverZone === "right" ? Theme.accent : Theme.muted
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                }
            }

            // Exact insertion indicator line
            Rectangle {
                id: dropIndicator
                visible: editor.dragging && (editor.hoverZone === "left" || editor.hoverZone === "center" || editor.hoverZone === "right")
                x: editor.indicatorX
                y: 7
                width: 4
                height: barStrip.height - 14
                radius: 2
                color: Theme.accent
                z: 15
            }
        }

        // ---- Floating Catalog & Toolbar Card --------------------------------
        Rectangle {
            id: catalogCard
            width: Math.min(780, Math.max(540, parent.width - 64))
            height: Math.min(540, Math.max(360, parent.height - barStrip.height - 64))
            anchors.horizontalCenter: parent.horizontalCenter
            y: editor.onBottom ? Math.max(20, barStrip.y - height - 20) : barStrip.y + barStrip.height + 20
            radius: Theme.panelRadius
            color: Theme.bg
            border.width: 1
            border.color: Theme.tint(Theme.tintBorder)
            clip: true

            // Toolbar header
            Item {
                id: cardHeader
                x: Theme.lg
                y: Theme.lg
                width: parent.width - 2 * Theme.lg
                height: 40

                Row {
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                    spacing: Theme.sm

                    Rectangle {
                        width: 32
                        height: 32
                        radius: Theme.radius
                        color: Qt.alpha(Theme.accent, 0.16)
                        anchors.verticalCenter: parent.verticalCenter

                        Icon {
                            anchors.centerIn: parent
                            text: Theme.icon.edit
                            color: Theme.accent
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        StyledText {
                            text: "Edit Bar"
                            font.bold: true
                        }

                        StyledText {
                            text: "Seret icon atau spacer ke Kiri, Tengah, atau Kanan. Tarik keluar bar untuk hapus."
                            color: Theme.muted
                            font.pixelSize: Theme.fontSizeSmall
                        }
                    }
                }

                Row {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: Theme.sm

                    Segmented {
                        anchors.verticalCenter: parent.verticalCenter
                        options: editor.barPositions
                        value: Settings.barPosition
                        onChanged: value => Settings.setBarPosition(value)
                    }

                    TextButton {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Reset"
                        onClicked: Settings.resetBarLayout()
                    }

                    TextButton {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Settings"
                        onClicked: {
                            Settings.stopEditBar()
                            editor.bar.openPanel = "settings"
                        }
                    }

                    TextButton {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Selesai"
                        filled: true
                        onClicked: Settings.stopEditBar()
                    }
                }
            }

            Rectangle {
                id: headerDivider
                x: Theme.lg
                y: cardHeader.y + cardHeader.height + Theme.md
                width: parent.width - 2 * Theme.lg
                height: 1
                color: Theme.tint(Theme.tintHover)
            }

            // Spacers section (fixed & expanding)
            Item {
                id: spacersSection
                x: Theme.lg
                y: headerDivider.y + headerDivider.height + Theme.md
                width: parent.width - 2 * Theme.lg
                height: 92

                SectionLabel {
                    id: spacerHeading
                    x: 0
                    y: 0
                    text: "Spacer (dapat dipasang lebih dari satu)"
                }

                Row {
                    y: spacerHeading.implicitHeight + Theme.xs
                    width: parent.width
                    height: parent.height - y
                    spacing: Theme.sm

                    Repeater {
                        model: Settings.spacerTypes

                        Rectangle {
                            id: spacerTile

                            required property var modelData
                            readonly property bool isFlex: modelData.spacerKind === "flex"

                            width: (parent.width - Theme.sm) / 2
                            height: parent.height
                            radius: Theme.radius
                            color: isFlex ? Qt.alpha(Theme.accent, 0.1) : Qt.alpha(Theme.secondary, 0.1)
                            border.width: 1
                            border.color: isFlex ? Qt.alpha(Theme.accent, 0.4) : Qt.alpha(Theme.secondary, 0.4)

                            MouseArea {
                                id: spacerDragArea
                                anchors.fill: parent
                                preventStealing: true
                                cursorShape: editor.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                                property real startX: 0
                                property real startY: 0
                                property bool started: false

                                onPressed: mouse => {
                                    const pt = spacerDragArea.mapToItem(editorRoot, mouse.x, mouse.y)
                                    startX = pt.x
                                    startY = pt.y
                                    started = false
                                }
                                onPositionChanged: mouse => {
                                    if (!pressed) return
                                    const pt = spacerDragArea.mapToItem(editorRoot, mouse.x, mouse.y)
                                    if (!started) {
                                        if (Math.abs(pt.x - startX) + Math.abs(pt.y - startY) < 5) return
                                        started = true
                                        editor.beginDrag({
                                            source: "catalog",
                                            widgetId: spacerTile.modelData.id,
                                            fromZone: "",
                                            fromIndex: -1,
                                            label: spacerTile.modelData.label,
                                            icon: spacerTile.modelData.icon
                                        }, pt.x, pt.y)
                                    } else {
                                        editor.updateDrag(pt.x, pt.y)
                                    }
                                }
                                onReleased: {
                                    if (started) {
                                        started = false
                                        editor.finishDrag()
                                    }
                                }
                                onCanceled: {
                                    if (started) {
                                        started = false
                                        editor.cancelDrag()
                                    }
                                }
                            }

                            Row {
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    top: parent.top
                                    margins: Theme.sm
                                }
                                spacing: Theme.sm

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: spacerTile.modelData.icon
                                    color: spacerTile.isFlex ? Theme.accent : Theme.secondary
                                }

                                Column {
                                    width: parent.width - 48
                                    spacing: 1

                                    StyledText {
                                        width: parent.width
                                        text: spacerTile.isFlex ? "Spacer Mengisi Ruang (Fill)" : "Spacer Tetap (Fixed)"
                                        font.weight: Font.Medium
                                        elide: Text.ElideRight
                                    }

                                    StyledText {
                                        width: parent.width
                                        text: spacerTile.isFlex
                                            ? "Otomatis meregang mengisi ruang kosong"
                                            : "Jarak tetap (klik angka px di bar untuk ubah ukuran)"
                                        color: Theme.muted
                                        font.pixelSize: Theme.fontSizeSmall
                                        elide: Text.ElideRight
                                    }
                                }

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Theme.icon.drag
                                    color: Theme.muted
                                    font.pixelSize: 15
                                }
                            }

                            Row {
                                anchors {
                                    right: parent.right
                                    bottom: parent.bottom
                                    margins: Theme.sm
                                }
                                spacing: Theme.xs

                                MiniActionChip {
                                    label: "+ Kiri"
                                    onClicked: Settings.addWidget(spacerTile.modelData.id, "left")
                                }
                                MiniActionChip {
                                    label: "+ Tengah"
                                    accent: true
                                    onClicked: Settings.addWidget(spacerTile.modelData.id, "center")
                                }
                                MiniActionChip {
                                    label: "+ Kanan"
                                    onClicked: Settings.addWidget(spacerTile.modelData.id, "right")
                                }
                            }
                        }
                    }
                }
            }

            // Icon Catalog header + filter controls
            Item {
                id: catalogControls
                x: Theme.lg
                y: spacersSection.y + spacersSection.height + Theme.md
                width: parent.width - 2 * Theme.lg
                height: 60

                SectionLabel {
                    x: 0
                    y: 0
                    text: "Katalog Icon & Widget"
                }

                Item {
                    y: 22
                    width: parent.width
                    height: 36

                    TextField {
                        id: catalogFilter
                        anchors {
                            left: parent.left
                            right: tabSwitcher.left
                            rightMargin: Theme.sm
                            verticalCenter: parent.verticalCenter
                        }
                        icon: Theme.icon.search
                        placeholder: "Cari icon atau widget..."
                        catchEscape: true
                        onEscaped: text = ""
                    }

                    Segmented {
                        id: tabSwitcher
                        anchors {
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                        }
                        options: editor.catalogTabs
                        value: editor.catalogTab
                        onChanged: value => editor.catalogTab = value
                    }
                }
            }

            // Scrollable 3-column icon catalog grid
            Flickable {
                id: catalogScroll
                x: Theme.lg
                y: catalogControls.y + catalogControls.height + Theme.xs
                width: parent.width - 2 * Theme.lg
                height: Math.max(80, parent.height - y - Theme.lg)
                clip: true
                contentWidth: width
                contentHeight: catalogGrid.implicitHeight + Theme.xs
                boundsBehavior: Flickable.StopAtBounds

                Grid {
                    id: catalogGrid
                    width: catalogScroll.width
                    columns: 3
                    spacing: Theme.sm

                    Repeater {
                        model: editor.filteredCatalog

                        Rectangle {
                            id: tile

                            required property var modelData
                            readonly property string currentZone: Settings.widgetZone(modelData.id)
                            readonly property bool onBar: currentZone !== ""

                            width: Math.floor((catalogGrid.width - 2 * Theme.sm) / 3)
                            height: 82
                            radius: Theme.radius
                            color: onBar ? Theme.tint(Theme.tintSelected) : Theme.surface
                            border.width: 1
                            border.color: onBar ? Qt.alpha(Theme.accent, 0.55) : Theme.tint(Theme.tintHover)

                            MouseArea {
                                id: tileDragArea
                                anchors.fill: parent
                                preventStealing: true
                                cursorShape: editor.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                                property real startX: 0
                                property real startY: 0
                                property bool started: false

                                onPressed: mouse => {
                                    const pt = tileDragArea.mapToItem(editorRoot, mouse.x, mouse.y)
                                    startX = pt.x
                                    startY = pt.y
                                    started = false
                                }
                                onPositionChanged: mouse => {
                                    if (!pressed) return
                                    const pt = tileDragArea.mapToItem(editorRoot, mouse.x, mouse.y)
                                    if (!started) {
                                        if (Math.abs(pt.x - startX) + Math.abs(pt.y - startY) < 5) return
                                        started = true
                                        editor.beginDrag({
                                            source: "catalog",
                                            widgetId: tile.modelData.id,
                                            fromZone: "",
                                            fromIndex: -1,
                                            label: tile.modelData.label,
                                            icon: tile.modelData.icon
                                        }, pt.x, pt.y)
                                    } else {
                                        editor.updateDrag(pt.x, pt.y)
                                    }
                                }
                                onReleased: {
                                    if (started) {
                                        started = false
                                        editor.finishDrag()
                                    }
                                }
                                onCanceled: {
                                    if (started) {
                                        started = false
                                        editor.cancelDrag()
                                    }
                                }
                            }

                            Row {
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    top: parent.top
                                    margins: Theme.sm
                                }
                                spacing: Theme.xs

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: tile.modelData.icon
                                    color: tile.onBar ? Theme.accent : Theme.secondary
                                }

                                Column {
                                    width: parent.width - 42
                                    spacing: 1

                                    StyledText {
                                        width: parent.width
                                        text: tile.modelData.label
                                        font.weight: Font.Medium
                                        elide: Text.ElideRight
                                    }

                                    StyledText {
                                        width: parent.width
                                        text: tile.modelData.description
                                        color: Theme.muted
                                        font.pixelSize: Theme.fontSizeSmall
                                        elide: Text.ElideRight
                                    }
                                }

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Theme.icon.drag
                                    color: Theme.muted
                                    font.pixelSize: 14
                                }
                            }

                            Row {
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    bottom: parent.bottom
                                    margins: Theme.sm
                                }
                                spacing: Theme.xs

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    implicitWidth: zoneBadgeText.implicitWidth + 10
                                    implicitHeight: 18
                                    radius: height / 2
                                    color: tile.onBar ? Qt.alpha(Theme.accent, 0.2) : Theme.tint(Theme.tintHover)

                                    StyledText {
                                        id: zoneBadgeText
                                        anchors.centerIn: parent
                                        text: tile.onBar ? editor.zoneDisplayName(tile.currentZone) : "Tersedia"
                                        color: tile.onBar ? Theme.accent : Theme.muted
                                        font.pixelSize: Theme.fontSizeSmall
                                    }
                                }

                                Item {
                                    width: Math.max(0, parent.width - 134)
                                    height: 1
                                }
                            }

                            Row {
                                anchors {
                                    right: parent.right
                                    bottom: parent.bottom
                                    margins: Theme.sm
                                }
                                spacing: 4

                                MiniActionChip {
                                    visible: tile.currentZone !== "center"
                                    label: "Tengah"
                                    accent: true
                                    onClicked: Settings.insertWidgetAt(tile.modelData.id, "center", 9999)
                                }

                                MiniActionChip {
                                    visible: !tile.onBar
                                    label: "+"
                                    onClicked: Settings.addWidget(tile.modelData.id, tile.modelData.defaultZone)
                                }

                                MiniActionChip {
                                    visible: tile.onBar
                                    label: "×"
                                    danger: true
                                    onClicked: Settings.removeWidget(tile.modelData.id)
                                }
                            }
                        }
                    }
                }

                StyledText {
                    anchors.centerIn: parent
                    visible: editor.filteredCatalog.length === 0
                    text: "Tidak ada widget yang cocok."
                    color: Theme.muted
                    font.pixelSize: Theme.fontSizeSmall
                }
            }
        }

        // ---- Floating Drag Ghost --------------------------------------------
        Rectangle {
            id: dragGhost
            visible: editor.dragging && editor.dragPayload !== null
            x: Math.max(4, Math.min(parent.width - width - 4, editor.dragX - width / 2))
            y: Math.max(4, Math.min(parent.height - height - 4, editor.dragY - height - 10))
            implicitWidth: ghostRow.implicitWidth + 20
            implicitHeight: 32
            radius: Theme.capsuleRadius
            color: editor.hoverZone === "remove" ? Qt.alpha(Theme.danger, 0.94) : Theme.surface
            border.width: 2
            border.color: editor.hoverZone === "remove" ? Theme.danger : Theme.accent
            z: 50

            Row {
                id: ghostRow
                anchors.centerIn: parent
                spacing: 6

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: editor.dragPayload?.icon ?? Theme.icon.widgets
                    color: editor.hoverZone === "remove" ? Theme.onAccent : Theme.accent
                    font.pixelSize: 15
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: editor.dragPayload?.label ?? ""
                    color: editor.hoverZone === "remove" ? Theme.onAccent : Theme.fg
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                }

                StyledText {
                    visible: editor.hoverZone !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: editor.hoverZone === "remove" ? "• Hapus"
                        : "→ " + editor.zoneDisplayName(editor.hoverZone)
                    color: editor.hoverZone === "remove" ? Theme.onAccent : Theme.accent
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Bold
                }
            }
        }
    }
}
