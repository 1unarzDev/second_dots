import QtQuick
import Caelestia.Config
import Caelestia.Scheme
import qs.services
import qs.utils

// L, R and case side by side, each with its own battery
Row {
    id: root

    required property var parts

    spacing: Tokens.spacing.medium
    visible: parts.length > 0

    Component.onCompleted: DeviceBattery.reload()

    Repeater {
        model: root.parts

        Row {
            id: part

            required property var modelData
            readonly property bool low: modelData.level < 20 && !modelData.charging

            spacing: Tokens.spacing.extraSmall / 2
            opacity: modelData.now ? 1 : 0.65

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: part.modelData.short
                color: Colours.palette.outline
                font: Tokens.font.body.small
            }

            MaterialIcon {
                anchors.verticalCenter: parent.verticalCenter
                text: Icons.getBatteryIcon(part.modelData.level / 100, part.modelData.charging)
                color: part.low ? Colours.palette.error : Colours.palette.onSurfaceVariant
                fontStyle: Tokens.font.icon.small
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: `${part.modelData.level}%`
                color: part.low ? Colours.palette.error : Colours.palette.onSurfaceVariant
                font: Tokens.font.body.small
            }
        }
    }
}
