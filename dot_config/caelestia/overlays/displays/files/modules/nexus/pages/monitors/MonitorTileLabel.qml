import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.services

// Text inside a display tile on the arrangement canvas (local overlay).
// Keeps an inner margin on every side and shrinks or wraps instead of running
// into the edges, which narrow portrait tiles otherwise do.
Item {
    id: root

    // The tile delegate from MonitorsPane: needs width, height, mon,
    // modelData.name, isSelected and isCurrentScreen
    required property var box

    readonly property color fg: box.isSelected ? Colours.palette.onPrimaryContainer : Colours.palette.onSurfaceVariant
    readonly property real inner: Math.max(0, width - Tokens.padding.medium * 2)
    readonly property string range: MonitorProfiles.workspaceRange(box.modelData.name)

    ColumnLayout {
        anchors.centerIn: parent
        width: root.inner
        spacing: Tokens.spacing.extraSmall / 2

        MaterialIcon {
            Layout.alignment: Qt.AlignHCenter
            visible: root.box.height > 96
            text: "monitor"
            fontStyle: Tokens.font.icon.medium
            color: root.fg
        }

        StyledText {
            Layout.fillWidth: true
            text: root.box.modelData.name
            font: Tokens.font.body.small
            color: root.fg
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            maximumLineCount: 2
            elide: Text.ElideRight
            fontSizeMode: Text.HorizontalFit
            minimumPointSize: 7
        }

        StyledText {
            Layout.fillWidth: true
            visible: root.box.height > 64
            text: root.box.mon ? Monitors.modeResolution(root.box.mon) : ""
            font: Tokens.font.label.small
            color: root.fg
            opacity: 0.85
            horizontalAlignment: Text.AlignHCenter
            fontSizeMode: Text.HorizontalFit
            minimumPointSize: 6
        }

        StyledText {
            Layout.fillWidth: true
            visible: root.range !== "" && root.box.height > 80
            text: qsTr("WS %1").arg(root.range)
            font: Tokens.font.label.small
            color: root.fg
            opacity: 0.7
            horizontalAlignment: Text.AlignHCenter
            fontSizeMode: Text.HorizontalFit
            minimumPointSize: 6
        }

        MaterialIcon {
            Layout.alignment: Qt.AlignHCenter
            visible: root.box.isCurrentScreen && root.box.height > 120
            text: "lock"
            fontStyle: Tokens.font.icon.small
            color: root.fg
            opacity: 0.55
        }
    }
}
