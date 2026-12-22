import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.theme
import qs.components

// Pure UI modal/page for the "1-Wallpaper-to-Theme" workflow.
// All backend execution lives in ThemeCreatorService passed via `service`.
Column {
    id: root

    required property var service
    property string errorText: ""

    readonly property string sanitizedName: nameField.text
        .toLowerCase()
        .replace(/[\s_]+/g, "-")
        .replace(/[^a-z0-9-]+/g, "")
        .replace(/-+/g, "-")
        .replace(/^-+|-+$/g, "")
    readonly property bool validName: sanitizedName !== ""
        && sanitizedName !== "templates"
        && sanitizedName !== "templates.user"
    readonly property bool busy: (service?.creating ?? false) || (service?.picking ?? false)
    readonly property bool canSubmit: validName
        && wallpaperField.text.trim() !== ""
        && service !== null
        && !busy

    signal cancelled()
    signal completed(string themeName)

    function reset() {
        nameField.text = ""
        wallpaperField.text = ""
        errorText = ""
    }

    function focusInput() {
        nameField.focusInput()
    }

    function cancel() {
        if (service?.creating ?? false) return
        reset()
        cancelled()
    }

    function submit() {
        if (!service || busy) return
        if (!validName) {
            errorText = "Enter a valid theme name (letters, numbers, spaces, or hyphens)."
            nameField.focusInput()
            return
        }
        const path = wallpaperField.text.trim()
        if (path === "") {
            errorText = "Choose a wallpaper image."
            wallpaperField.focusInput()
            return
        }
        errorText = ""
        service.createTheme(nameField.text.trim(), path)
    }

    spacing: Theme.md

    Connections {
        target: root.service
        function onWallpaperPicked(path) {
            if (!root.visible) return
            wallpaperField.text = path
            root.errorText = ""
        }
        function onPickerError(message) {
            if (!root.visible) return
            root.errorText = message
        }
        function onCreated(themeName) {
            if (!root.visible) return
            root.reset()
            root.completed(themeName)
        }
        function onFailed(message) {
            if (!root.visible) return
            root.errorText = message
        }
    }

    RowLayout {
        width: parent.width
        spacing: Theme.sm

        IconButton {
            icon: Theme.icon.left
            enabled: !(root.service?.creating ?? false)
            onClicked: root.cancel()
        }

        Column {
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                text: "New Theme"
                font.bold: true
            }
            StyledText {
                text: "Wallpaper to Theme"
                color: Theme.muted
                font.pixelSize: Theme.fontSizeSmall
            }
        }
    }

    Column {
        width: parent.width
        spacing: Theme.xs

        SectionLabel {
            text: "Theme name"
        }

        TextField {
            id: nameField
            width: parent.width
            icon: Theme.icon.palette
            placeholder: "e.g. Fajr Dusk"
            catchEscape: true
            invalid: nameField.text.trim() !== "" && !root.validName
            enabled: !(root.service?.creating ?? false)
            onAccepted: root.submit()
            onEscaped: root.cancel()
        }

        StyledText {
            visible: nameField.text.trim() !== ""
            leftPadding: Theme.sm
            text: root.validName ? `Folder: user/themes/${root.sanitizedName}` : "Name cannot be empty or reserved"
            color: root.validName ? Theme.muted : Theme.danger
            font.pixelSize: Theme.fontSizeSmall
        }
    }

    Column {
        width: parent.width
        spacing: Theme.xs

        SectionLabel {
            text: "Wallpaper"
        }

        RowLayout {
            width: parent.width
            spacing: Theme.md

            ClippingRectangle {
                Layout.preferredWidth: 112
                Layout.preferredHeight: 64
                radius: Theme.radius
                color: Theme.surface
                border.width: 1
                border.color: Theme.tint(Theme.tintBorder)

                Image {
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(224, 128)
                    source: root.visible && wallpaperField.text.trim() !== ""
                        ? "file://" + wallpaperField.text.trim()
                        : ""
                }

                Icon {
                    anchors.centerIn: parent
                    visible: wallpaperField.text.trim() === ""
                    text: Theme.icon.wallpaper
                    color: Theme.muted
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Theme.xs

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.sm

                    TextField {
                        id: wallpaperField
                        Layout.fillWidth: true
                        icon: Theme.icon.wallpaper
                        placeholder: "/path/to/wallpaper.png"
                        catchEscape: true
                        enabled: !(root.service?.creating ?? false)
                        onAccepted: root.submit()
                        onEscaped: root.cancel()
                    }

                    TextButton {
                        text: (root.service?.picking ?? false) ? "Picking…" : "Browse"
                        enabled: !root.busy
                        onClicked: root.service?.pickWallpaper()
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    text: "Supports JPG, JPEG, PNG, and WebP. Bundled inside your user theme."
                    color: Theme.muted
                    font.pixelSize: Theme.fontSizeSmall
                    elide: Text.ElideRight
                }
            }
        }
    }

    StyledText {
        width: parent.width
        visible: root.errorText !== ""
        text: root.errorText
        color: Theme.danger
        font.pixelSize: Theme.fontSizeSmall
        wrapMode: Text.WordWrap
    }

    RowLayout {
        width: parent.width
        spacing: Theme.sm

        Spinner {
            visible: root.service?.creating ?? false
            color: Theme.accent
        }

        StyledText {
            visible: root.service?.creating ?? false
            text: "Generating & applying theme…"
            color: Theme.muted
            font.pixelSize: Theme.fontSizeSmall
        }

        Item { Layout.fillWidth: true }

        TextButton {
            text: "Cancel"
            enabled: !(root.service?.creating ?? false)
            onClicked: root.cancel()
        }

        TextButton {
            text: "Create & Apply"
            filled: true
            enabled: root.canSubmit
            opacity: root.canSubmit ? 1 : Theme.dimmed
            onClicked: root.submit()
        }
    }
}
