import QtQuick
import Quickshell
import qs.theme
import qs.components
import qs.system

// Small label beside a bar item, shown after the pointer has rested on it.
PopupWindow {
    id: root

    required property Item target
    property string text
    // Whether the owner is hovered right now.
    property bool hovered: false
    // Set once the pointer has stayed for the delay.
    property bool ready: false
    readonly property bool onBottom: Settings.barPosition === "bottom"

    onHoveredChanged: {
        ready = false
        if (hovered) delay.restart()
        else delay.stop()
    }

    Timer {
        id: delay
        interval: Theme.tooltipDelay
        onTriggered: root.ready = true
    }

    anchor.item: target
    anchor.edges: onBottom ? Edges.Top : Edges.Bottom
    anchor.gravity: onBottom ? Edges.Top : Edges.Bottom
    visible: ready && hovered && text !== ""
    implicitWidth: label.implicitWidth + 2 * Theme.sm
    // The space between the label and target clears the bar edge.
    implicitHeight: label.implicitHeight + Theme.sm + Theme.tooltipGap
    color: "transparent"

    Rectangle {
        anchors {
            fill: parent
            topMargin: root.onBottom ? 0 : Theme.tooltipGap
            bottomMargin: root.onBottom ? Theme.tooltipGap : 0
        }
        radius: Theme.capsuleRadius
        color: Theme.surface
        border.width: 1
        border.color: Theme.tint(Theme.tintBorder)

        StyledText {
            id: label
            anchors.centerIn: parent
            text: root.text
            font.pixelSize: Theme.fontSizeSmall
        }
    }
}
