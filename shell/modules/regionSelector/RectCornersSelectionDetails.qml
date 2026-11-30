import qs.modules.common
import qs.modules.common.widgets
import QtQuick

Item {
    id: root
    required property real regionX
    required property real regionY
    required property real regionWidth
    required property real regionHeight
    required property real mouseX
    required property real mouseY
    required property color color
    required property color overlayColor
    property bool showAimLines: Config.options?.regionSelector?.rect?.showAimLines ?? true
    // LowPan Shells: recorte em ajuste (alças nos cantos e lados; as linhas de mira somem)
    property bool adjusting: false

    // Overlay to darken screen
    // Base dark overlay around region
    Rectangle {
        id: darkenOverlay
        z: 1
        anchors {
            left: parent.left
            top: parent.top
            leftMargin: root.regionX - darkenOverlay.border.width
            topMargin: root.regionY - darkenOverlay.border.width
        }
        width: root.regionWidth + darkenOverlay.border.width * 2
        height: root.regionHeight + darkenOverlay.border.width * 2
        color: "transparent"
        border.color: root.overlayColor
        border.width: Math.max(root.width, root.height)
    }

    // Selection border
    Rectangle {
        id: selectionBorder
        z: 1
        anchors {
            left: parent.left
            top: parent.top
            leftMargin: root.regionX
            topMargin: root.regionY
        }
        width: root.regionWidth
        height: root.regionHeight
        color: "transparent"
        border.color: root.color
        border.width: 2
        // Rounding disabled: QML border-based overlay doesn't support inner radius
        // Would need ShaderEffect or multiple rectangles to implement properly
        radius: 0
    }

    StyledText {
        z: 2
        anchors {
            top: selectionBorder.bottom
            right: selectionBorder.right
            margins: 8
        }
        color: root.color
        text: `${Math.round(root.regionWidth)} × ${Math.round(root.regionHeight)}`
    }

    // Alças (ajuste antes de capturar)
    Repeater {
        model: root.adjusting ? [[0, 0], [0.5, 0], [1, 0], [0, 0.5], [1, 0.5], [0, 1], [0.5, 1], [1, 1]] : []
        delegate: Rectangle {
            required property var modelData
            z: 3
            width: 10
            height: 10
            radius: 5
            x: root.regionX + root.regionWidth * modelData[0] - width / 2
            y: root.regionY + root.regionHeight * modelData[1] - height / 2
            color: root.color
            border.color: root.overlayColor
            border.width: 1
        }
    }

    // Coord lines
    Rectangle { // Vertical
        visible: root.showAimLines && !root.adjusting
        opacity: 0.2
        z: 2
        x: root.mouseX
        anchors {
            top: parent.top
            bottom: parent.bottom
        }
        width: 1
        color: root.color
    }
    Rectangle { // Horizontal
        visible: root.showAimLines && !root.adjusting
        opacity: 0.2
        z: 2
        y: root.mouseY
        anchors {
            left: parent.left
            right: parent.right
        }
        height: 1
        color: root.color
    }
}
