import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.theme
import qs.components

// Minimal searchable overlay listing and executing Fajr CLI commands.
// Commands come from fajr-commands.sh --json (loaded on open; no polling).
PanelWindow {
    id: root

    property bool isOpen: false
    property var commands: []
    property string rawJson: ""
    property int selectedIndex: 0

    signal opened()

    readonly property var filteredCommands: {
        const terms = searchInput.text.trim().toLowerCase().split(/\s+/).filter(term => term !== "")
        if (terms.length === 0) return root.commands
        return root.commands.filter(entry => {
            const haystack = [
                entry.title ?? "",
                entry.description ?? "",
                entry.command ?? "",
                entry.id ?? ""
            ].join(" ").toLowerCase()
            return terms.every(term => haystack.includes(term))
        })
    }

    function pickScreen() {
        const focused = Hyprland.focusedMonitor?.name ?? ""
        return Quickshell.screens.find(s => s.name === focused) ?? Quickshell.screens[0] ?? null
    }

    function open() {
        const target = pickScreen()
        if (target) root.screen = target
        isOpen = true
        opened()
    }

    function close() {
        isOpen = false
    }

    function toggle() {
        if (isOpen) close()
        else open()
    }

    function moveSelection(delta) {
        const count = filteredCommands.length
        if (count === 0) {
            selectedIndex = 0
            return
        }
        selectedIndex = Math.max(0, Math.min(count - 1, selectedIndex + delta))
        commandList.positionViewAtIndex(selectedIndex, ListView.Contain)
    }

    function expandHome(token) {
        const home = Quickshell.env("HOME") || ""
        if (home === "") return token
        if (token === "~") return home
        if (token.startsWith("~/")) return home + token.slice(1)
        if (token.startsWith("$HOME/")) return home + token.slice(5)
        if (token === "$HOME") return home
        return token
    }

    function tokenizeCommand(cmdStr) {
        const args = []
        let current = ""
        let inSingle = false
        let inDouble = false
        let escaping = false
        let hasToken = false

        for (let i = 0; i < cmdStr.length; i++) {
            const ch = cmdStr[i]
            if (escaping) {
                current += ch
                escaping = false
                hasToken = true
                continue
            }
            if (ch === "\\" && !inSingle) {
                escaping = true
                hasToken = true
                continue
            }
            if (ch === "'" && !inDouble) {
                inSingle = !inSingle
                hasToken = true
                continue
            }
            if (ch === "\"" && !inSingle) {
                inDouble = !inDouble
                hasToken = true
                continue
            }
            if (!inSingle && !inDouble && /\s/.test(ch)) {
                if (hasToken) {
                    args.push(expandHome(current))
                    current = ""
                    hasToken = false
                }
                continue
            }
            current += ch
            hasToken = true
        }
        if (hasToken) args.push(expandHome(current))
        return args
    }

    function execute(entry) {
        if (!entry || !entry.command) return
        const cmd = String(entry.command).trim()
        if (cmd === "") return
        const needsTerminal = Boolean(entry.terminal)
        root.close()

        if (needsTerminal) {
            const term = (Quickshell.env("TERMINAL") || "ghostty").trim()
            const hold = cmd + "; status=$?; echo; read -rp 'Press Enter to close...' _; exit $status"
            Quickshell.execDetached([term, "-e", "bash", "-lc", hold])
            return
        }

        const argv = root.tokenizeCommand(cmd)
        if (argv.length === 0) return
        if (!directRunner.running) {
            directRunner.command = argv
            directRunner.running = true
        } else {
            extraRunner.createObject(root, { command: argv, running: true })
        }
    }

    function activateSelected() {
        if (filteredCommands.length === 0) return
        execute(filteredCommands[selectedIndex] ?? filteredCommands[0])
    }

    onFilteredCommandsChanged: {
        if (filteredCommands.length === 0) selectedIndex = 0
        else if (selectedIndex >= filteredCommands.length) selectedIndex = filteredCommands.length - 1
    }

    onIsOpenChanged: {
        if (!isOpen) return
        searchInput.text = ""
        selectedIndex = 0
        if (!registryLoader.running) registryLoader.running = true
        Qt.callLater(() => searchInput.forceActiveFocus())
    }

    visible: root.isOpen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-panel"
    WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Process {
        id: registryLoader
        command: [
            "bash",
            "-c",
            "script=\"$HOME/.local/bin/fajr-commands.sh\"; [ -x \"$script\" ] || script=\"$1\"; exec \"$script\" --json",
            "bash",
            Quickshell.shellDir + "/../../.local/bin/fajr-commands.sh"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const trimmed = text.trim()
                if (trimmed === "" || trimmed === root.rawJson) return
                try {
                    const parsed = JSON.parse(trimmed)
                    if (Array.isArray(parsed)) {
                        root.rawJson = trimmed
                        root.commands = parsed
                    }
                } catch (e) {
                    console.log("commandPalette: failed to parse registry:", e.message)
                }
            }
        }
    }

    Process {
        id: directRunner
    }

    Component {
        id: extraRunner
        Process {
            onExited: destroy()
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: root.close()
    }

    Rectangle {
        id: card

        width: Math.min(560, parent.width - 2 * Theme.lg)
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.max(Theme.lg, Math.round(parent.height * 0.2))
        height: cardColumn.implicitHeight + 2 * Theme.md
        radius: Theme.radius
        color: Theme.bg
        border.width: 1
        border.color: Theme.tint(Theme.tintBorder)

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        ColumnLayout {
            id: cardColumn

            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: Theme.md
            }
            spacing: Theme.sm

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.sm

                Icon {
                    text: Theme.icon.search
                    color: Theme.muted
                }

                Item {
                    Layout.fillWidth: true
                    implicitHeight: Theme.controlSize + Theme.xs

                    TextInput {
                        id: searchInput

                        anchors.fill: parent
                        verticalAlignment: TextInput.AlignVCenter
                        clip: true
                        color: Theme.fg
                        selectionColor: Theme.tint(Theme.tintSelected)
                        selectedTextColor: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                        onTextChanged: root.selectedIndex = 0
                        Keys.onPressed: event => {
                            const ctrl = event.modifiers & Qt.ControlModifier
                            if (event.key === Qt.Key_Escape) {
                                root.close()
                            } else if (event.key === Qt.Key_Down || (ctrl && (event.key === Qt.Key_N || event.key === Qt.Key_J))) {
                                root.moveSelection(1)
                            } else if (event.key === Qt.Key_Up || (ctrl && (event.key === Qt.Key_P || event.key === Qt.Key_K))) {
                                root.moveSelection(-1)
                            } else if (event.key === Qt.Key_PageDown) {
                                root.moveSelection(Theme.pageStep)
                            } else if (event.key === Qt.Key_PageUp) {
                                root.moveSelection(-Theme.pageStep)
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                root.activateSelected()
                            } else {
                                return
                            }
                            event.accepted = true
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: searchInput.text === ""
                            text: "Search commands…"
                            color: Theme.muted
                        }
                    }
                }

                StyledText {
                    text: "ESC"
                    color: Theme.muted
                    font.pixelSize: Theme.fontSizeSmall
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.tint(Theme.tintBorder)
            }

            ListView {
                id: commandList

                Layout.fillWidth: true
                Layout.preferredHeight: root.filteredCommands.length === 0 ? 56 : Math.min(contentHeight, 352)
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                spacing: 2
                model: root.isOpen ? root.filteredCommands : []
                currentIndex: root.selectedIndex

                delegate: Rectangle {
                    id: row

                    required property var modelData
                    required property int index
                    readonly property bool selected: index === root.selectedIndex

                    width: ListView.view.width
                    height: 44
                    radius: Theme.radius
                    color: selected
                        ? Theme.tint(Theme.tintSelected)
                        : (rowMouse.containsMouse ? Theme.tint(Theme.tintHover) : "transparent")

                    RowLayout {
                        anchors { fill: parent; leftMargin: Theme.sm; rightMargin: Theme.sm }
                        spacing: Theme.sm

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            StyledText {
                                Layout.fillWidth: true
                                text: row.modelData.title ?? row.modelData.id ?? ""
                                color: row.selected ? Theme.accent : Theme.fg
                                font.bold: row.selected
                                elide: Text.ElideRight
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: row.modelData.description ?? row.modelData.command ?? ""
                                color: Theme.muted
                                font.pixelSize: Theme.fontSizeSmall
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle {
                            visible: Boolean(row.modelData.terminal)
                            radius: Theme.xs
                            color: Theme.surface
                            border.width: 1
                            border.color: Theme.tint(Theme.tintBorder)
                            implicitWidth: termLabel.implicitWidth + Theme.sm
                            implicitHeight: termLabel.implicitHeight + 2

                            StyledText {
                                id: termLabel
                                anchors.centerIn: parent
                                text: "terminal"
                                color: Theme.muted
                                font.pixelSize: Theme.fontSizeSmall
                            }
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            root.selectedIndex = row.index
                            root.execute(row.modelData)
                        }
                    }
                }

                StyledText {
                    anchors.centerIn: parent
                    visible: root.filteredCommands.length === 0
                    text: "No matching commands"
                    color: Theme.muted
                }
            }
        }
    }
}
