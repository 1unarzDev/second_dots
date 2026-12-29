pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.containers
import qs.services
import qs.modules.nexus.pages.monitors

// Keep/Revert pill at the top of every screen while a display change waits
// for confirmation (local overlay). It is there even when Nexus was closed or
// sits on a screen that just went dark, so the countdown is never invisible.
// The one on the focused monitor takes the keyboard and starts on Revert.
Variants {
    id: root

    // The focused monitor may have just been turned off or made a mirror
    readonly property string keyboardScreen: {
        const names = Quickshell.screens.map(s => s.name);
        const focused = Hypr.focusedMonitor?.name ?? "";
        return names.includes(focused) ? focused : (names[0] ?? "");
    }

    model: Quickshell.screens

    StyledWindow {
        id: win

        required property ShellScreen modelData
        readonly property bool hasKeyboard: root.keyboardScreen === modelData?.name

        screen: modelData
        name: "monitor-confirm"
        visible: Monitors.confirming

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: hasKeyboard ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        anchors.top: true
        // Plain pixels: Tokens on the window itself resolve before its screen
        // is set and warn
        margins.top: 24

        implicitWidth: Math.min((modelData?.width ?? 560) - 32, 560)
        implicitHeight: pill.implicitHeight

        StyledRect {
            id: pill

            anchors.fill: parent
            implicitHeight: bar.implicitHeight + Tokens.padding.medium * 2
            radius: Tokens.rounding.full
            color: Colours.palette.surfaceContainerHigh

            // The Enter that applied the change may still be down: repeats
            // never count, nor does anything right after the pill appears
            focus: true
            Keys.onPressed: event => {
                event.accepted = true;
                if (event.isAutoRepeat || settle.running)
                    return;
                switch (event.key) {
                case Qt.Key_Left:
                case Qt.Key_Right:
                case Qt.Key_Tab:
                case Qt.Key_Backtab:
                case Qt.Key_H:
                case Qt.Key_L:
                    bar.choice = bar.choice === "keep" ? "revert" : "keep";
                    break;
                case Qt.Key_Return:
                case Qt.Key_Enter:
                case Qt.Key_Space:
                    if (bar.choice === "keep")
                        Monitors.keepChanges();
                    else
                        Monitors.revertChanges();
                    break;
                case Qt.Key_Escape:
                    Monitors.revertChanges();
                    break;
                }
            }

            Timer {
                id: settle

                interval: 400
            }

            Connections {
                function onGuardTokenChanged(): void {
                    bar.choice = "revert";
                    settle.restart();
                }

                target: Monitors
            }

            ConfirmBar {
                id: bar

                choice: "revert"

                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                anchors.leftMargin: Tokens.padding.large
            }
        }
    }
}
