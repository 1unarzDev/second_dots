import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.services

// Keep/Revert countdown for any applied display change (local overlay). Shown
// on every Displays page and in the on-screen pill, so confirming never needs
// a trip back to the overview.
RowLayout {
    id: root

    // Which button the keyboard is on, "" when it is not used here
    property string choice

    visible: Monitors.confirming
    spacing: Tokens.spacing.small

    MaterialIcon {
        text: "timer"
        fontStyle: Tokens.font.icon.small
        color: Colours.palette.primary
    }

    StyledText {
        Layout.fillWidth: true
        text: qsTr("Keep this layout? Undoing in %1s").arg(Monitors.confirmSecondsLeft)
        font: Tokens.font.label.medium
        color: Colours.palette.primary
        wrapMode: Text.WordWrap
    }

    TextButton {
        type: root.choice === "revert" ? TextButton.Filled : TextButton.Text
        isRound: true
        horizontalPadding: Tokens.padding.large
        text: qsTr("Revert")
        onClicked: Monitors.revertChanges()
    }

    TextButton {
        type: root.choice === "revert" ? TextButton.Text : TextButton.Filled
        isRound: true
        horizontalPadding: Tokens.padding.large
        text: qsTr("Keep")
        onClicked: Monitors.keepChanges()
    }
}
