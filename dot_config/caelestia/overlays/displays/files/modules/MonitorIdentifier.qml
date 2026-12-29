pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.containers
import qs.services

Variants {
    id: root

    readonly property bool active: Monitors.identifying

    model: Quickshell.screens

    StyledWindow {
        id: win

        required property ShellScreen modelData
        readonly property var monitor: Hypr.monitorFor(modelData)
        readonly property var monitorData: Hyprctl.monitors.find(m => m.id == monitor?.id)

        screen: modelData
        name: "monitor-identifier"
        visible: root.active || identifierRect.opacity > 0

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.exclusionMode: ExclusionMode.Ignore

        anchors.top: true
        anchors.bottom: true
        anchors.left: true
        anchors.right: true

        // Click anywhere on the overlay to dismiss
        MouseArea {
            anchors.fill: parent
            onClicked: Monitors.stopIdentification()
        }

        StyledRect {
            id: identifierRect

            anchors.centerIn: parent
            implicitWidth: Tokens.padding.large * 14
            implicitHeight: Tokens.padding.large * 14
            radius: Tokens.rounding.large
            color: Colours.tPalette.surfaceContainer
            opacity: root.active ? 0.92 : 0

            // Prevent the MouseArea behind from stealing this click
            MouseArea {
                anchors.fill: parent
                onClicked: Monitors.stopIdentification()
            }

            ColumnLayout {
                anchors.centerIn: parent
                spacing: Tokens.spacing.small

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: MonitorProfiles.monitorNumber(win.modelData.name) || "–"
                    font.pointSize: 96
                    font.bold: true
                    color: Colours.palette.primary
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: win.monitorData?.name ?? Hyprctl.monitors[win.monitor?.id]?.name ?? ""
                    font: Tokens.font.body.medium
                    color: Colours.palette.onSurfaceVariant
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    visible: text !== ""
                    text: MonitorProfiles.workspaceRange(win.modelData.name) ? qsTr("Workspaces %1").arg(MonitorProfiles.workspaceRange(win.modelData.name)) : ""
                    font: Tokens.font.label.medium
                    color: Colours.palette.onSurfaceVariant
                }
            }

            Behavior on opacity {
                Anim {}
            }
        }
    }
}
