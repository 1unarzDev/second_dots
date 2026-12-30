pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls

Item {
    id: root

    required property var modelData
    required property int index
    required property ListView list

    readonly property bool current: ListView.isCurrentItem
    readonly property var pictures: modelData.clipThumb ? [clipFile] : modelData.thumbs ?? []
    readonly property bool picture: pictures.length > 0
    property string clipFile

    signal hovered(index: int, at: point)
    signal activated(row: var)
    signal acted(row: var, action: string)

    implicitHeight: Tokens.sizes.launcher.itemHeight * (picture ? 1.7 : 1)
    width: list.width

    StateLayer {
        radius: Tokens.rounding.large
        stateOpacity: 0 // The selection follows the mouse
        onClicked: root.activated(root.modelData)
        onPositionChanged: e => root.hovered(root.index, mapToItem(null, e.x, e.y))
    }

    Item {
        anchors.fill: parent
        anchors.leftMargin: Tokens.padding.medium
        anchors.rightMargin: Tokens.padding.medium
        anchors.topMargin: Tokens.padding.small
        anchors.bottomMargin: Tokens.padding.small

        MaterialIcon {
            id: icon

            anchors.verticalCenter: parent.verticalCenter
            visible: !root.picture
            text: root.modelData.icon
            color: root.modelData.main ? Colours.palette.primary : Colours.palette.onSurfaceVariant
            fontStyle: Tokens.font.icon.builders.large.scale(1.3).build()
        }

        ClipRect {
            id: frame

            visible: root.picture
            anchors.verticalCenter: parent.verticalCenter
            implicitHeight: parent.height
            implicitWidth: parent.height * 1.6
            radius: Tokens.rounding.medium
            color: Colours.tPalette.surfaceContainerHigh

            // One picture, two or three side by side, or four
            Grid {
                id: grid

                readonly property int count: root.pictures.length

                anchors.fill: parent
                columns: count === 4 ? 2 : count
                spacing: 2

                Repeater {
                    model: root.pictures

                    Image {
                        required property string modelData

                        width: (grid.width - grid.spacing * (grid.columns - 1)) / grid.columns
                        height: grid.count === 4 ? (grid.height - grid.spacing) / 2 : grid.height
                        asynchronous: true
                        cache: false
                        autoTransform: true
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: 320
                        source: modelData ? `file://${modelData.split("/").map(encodeURIComponent).join("/")}` : ""
                    }
                }
            }
        }

        Column {
            anchors.left: root.picture ? frame.right : icon.right
            anchors.leftMargin: Tokens.spacing.medium
            anchors.right: actions.left
            anchors.rightMargin: Tokens.spacing.small
            anchors.verticalCenter: parent.verticalCenter

            StyledText {
                width: parent.width
                text: root.modelData.title
                font: Tokens.font.body.medium
                elide: Text.ElideRight
                maximumLineCount: 1
            }

            StyledText {
                width: parent.width
                visible: text
                text: root.modelData.sub
                color: Colours.palette.outline
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }

        Row {
            id: actions

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: root.current

            Repeater {
                model: root.current ? root.modelData.actions : []

                IconButton {
                    required property string modelData

                    type: IconButton.Text
                    icon: ({ copy: "content_copy", open: "open_in_new", save: "download", send: "send_to_mobile", remove: "delete" })[modelData]
                    onClicked: root.acted(root.modelData, modelData)
                }
            }
        }
    }

    // A clipboard picture is written out once, for this login only
    Process {
        running: !!root.modelData.clipThumb
        command: ["sh", "-c", "umask 077; mkdir -p \"$1\"; f=\"$1/$2\"; [ -s \"$f\" ] || { cliphist decode \"$2\" > \"$f.$$\" && mv \"$f.$$\" \"$f\"; }", "sh", Share.thumbs, root.modelData.clipThumb ?? ""]
        onExited: root.clipFile = `${Share.thumbs}/${root.modelData.clipThumb}` // qmllint disable signal-handler-parameters
    }
}
