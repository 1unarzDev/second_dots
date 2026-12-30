import QtQuick
import Caelestia.Config
import Caelestia.Scheme
import qs.components

StyledRect {
    id: root

    required property var modelData
    required property int index
    property bool current // The keyboard is here
    property bool open

    readonly property color onColour: open ? Colours.palette.onSecondaryContainer : Colours.palette.onSurface

    signal hovered(at: point)
    signal clicked

    implicitWidth: Math.max(80, label.implicitWidth + Tokens.padding.medium * 2)
    implicitHeight: column.implicitHeight + Tokens.padding.medium * 2
    radius: Tokens.rounding.large
    color: open ? Colours.palette.secondaryContainer : Qt.alpha(Colours.palette.onSurface, current ? 0.1 : 0)

    StateLayer {
        stateOpacity: 0 // The selection follows the mouse
        color: root.onColour
        onClicked: root.clicked()
        onPositionChanged: e => root.hovered(mapToItem(null, e.x, e.y))
    }

    Column {
        id: column

        anchors.centerIn: parent
        spacing: Tokens.spacing.extraSmall

        MaterialIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            text: SpaceMenu.icon(root.modelData)
            fill: root.open ? 1 : 0
            color: root.open || root.current ? root.onColour : Colours.palette.onSurfaceVariant
            fontStyle: Tokens.font.icon.large
        }

        StyledText {
            id: label

            anchors.horizontalCenter: parent.horizontalCenter
            text: root.modelData.label
            color: root.open || root.current ? root.onColour : Colours.palette.onSurfaceVariant
            font: Tokens.font.body.small
        }

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.modelData.letter
            color: root.open ? root.onColour : Colours.palette.primary
            font: Tokens.font.body.builders.small.weight(Font.Bold).build()
        }
    }
}
