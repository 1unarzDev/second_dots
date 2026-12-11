pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components.controls
import qs.services

// Extend / Mirror / Only <display> in one click (local overlay). Mirror copies
// the display Nexus is open on, since that is the one being looked at.
// internalChecked is bound rather than toggled: the state comes from Hyprland,
// not from the click, and a revert has to show up here too.
Flow {
    id: root

    // Connector of the screen hosting the page
    property string hostName: ""

    readonly property string mirrorTarget: Monitors.findMonitorByName(root.hostName) ? root.hostName : (Monitors.arrangedMonitors()[0]?.name ?? "")

    visible: DisplayPresets.available
    spacing: Tokens.spacing.small

    IconTextButton {
        icon: "splitscreen_right"
        text: qsTr("Extend")
        isRound: true
        internalChecked: DisplayPresets.current === "extend"
        type: IconTextButton.Tonal
        horizontalPadding: Tokens.padding.large
        verticalPadding: Tokens.padding.small
        disabled: Monitors.confirming
        onClicked: DisplayPresets.extend()
    }

    IconTextButton {
        icon: "content_copy"
        text: root.mirrorTarget ? qsTr("Mirror %1").arg(root.mirrorTarget) : qsTr("Mirror")
        isRound: true
        internalChecked: DisplayPresets.current === "mirror"
        type: IconTextButton.Tonal
        horizontalPadding: Tokens.padding.large
        verticalPadding: Tokens.padding.small
        disabled: Monitors.confirming || !root.mirrorTarget
        onClicked: DisplayPresets.mirror(root.mirrorTarget)
    }

    Repeater {
        model: Monitors.sourceMonitors().map(m => m.name)

        IconTextButton {
            required property string modelData

            icon: "monitor"
            text: qsTr("Only %1").arg(modelData)
            isRound: true
            internalChecked: DisplayPresets.current === `only:${modelData}`
            type: IconTextButton.Tonal
            horizontalPadding: Tokens.padding.large
            verticalPadding: Tokens.padding.small
            disabled: Monitors.confirming
            onClicked: DisplayPresets.only(modelData)
        }
    }
}
