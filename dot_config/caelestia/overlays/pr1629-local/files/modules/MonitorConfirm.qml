pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Caelestia.Config
import qs.components
import qs.components.containers
import qs.services
import qs.modules.nexus.pages.monitors

// Keep/Revert pill at the top of every screen while a display change waits
// for confirmation (local overlay). It is there even when Nexus was closed or
// sits on a screen that just went dark, so the countdown is never invisible.
Variants {
    model: Quickshell.screens

    StyledWindow {
        id: win

        required property ShellScreen modelData

        screen: modelData
        name: "monitor-confirm"
        visible: Monitors.confirming

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        anchors.top: true
        // Plain pixels: Tokens on the window itself resolve before its screen
        // is set and warn
        margins.top: 24

        implicitWidth: Math.min(modelData.width - 32, 560)
        implicitHeight: pill.implicitHeight

        StyledRect {
            id: pill

            anchors.fill: parent
            implicitHeight: bar.implicitHeight + Tokens.padding.medium * 2
            radius: Tokens.rounding.full
            color: Colours.palette.m3surfaceContainerHigh

            ConfirmBar {
                id: bar

                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                anchors.leftMargin: Tokens.padding.large
            }
        }
    }
}
