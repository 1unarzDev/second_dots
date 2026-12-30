import QtQuick
import Quickshell.Services.UPower
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.utils

// The battery and the power profile, over the whole width of the menu
Column {
    id: root

    readonly property UPowerDevice battery: UPower.displayDevice
    readonly property bool charging: !UPower.onBattery
    readonly property string time: {
        const s = charging ? battery.timeToFull : battery.timeToEmpty;
        if (s <= 0)
            return charging ? (battery.percentage > 0.99 ? "Full" : "Plugged in") : "On battery";
        const h = Math.floor(s / 3600);
        const m = Math.floor(s / 60) % 60;
        return `${h ? `${h} h ` : ""}${m} min ${charging ? "until full" : "left"}`;
    }

    spacing: Tokens.spacing.large

    Item {
        width: parent.width
        implicitHeight: level.implicitHeight
        visible: root.battery.isLaptopBattery

        MaterialIcon {
            id: icon

            anchors.verticalCenter: parent.verticalCenter
            text: Icons.getBatteryIcon(root.battery.percentage, root.charging)
            color: root.battery.percentage < 0.2 && !root.charging ? Colours.palette.error : Colours.palette.primary
            fontStyle: Tokens.font.icon.large
        }

        StyledText {
            id: level

            anchors.left: icon.right
            anchors.leftMargin: Tokens.spacing.small
            text: `${Math.round(root.battery.percentage * 100)}%`
            font: Tokens.font.title.medium
        }

        StyledText {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: root.time
            color: Colours.palette.onSurfaceVariant
        }
    }

    Row {
        id: profiles

        width: parent.width
        spacing: Tokens.spacing.small

        Repeater {
            model: [
                { profile: PowerProfile.PowerSaver, icon: "energy_savings_leaf", label: "Power saver" },
                { profile: PowerProfile.Balanced, icon: "balance", label: "Balanced" },
                { profile: PowerProfile.Performance, icon: "rocket_launch", label: "Performance" }
            ].filter(p => p.profile !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile)

            StyledRect {
                id: choice

                required property var modelData
                required property int index
                readonly property bool current: PowerProfiles.profile === modelData.profile
                readonly property int count: PowerProfiles.hasPerformanceProfile ? 3 : 2

                width: (profiles.width - profiles.spacing * (count - 1)) / count
                implicitHeight: inside.implicitHeight + Tokens.padding.medium * 2
                radius: Tokens.rounding.large
                color: current ? Colours.palette.primary : Colours.tPalette.surfaceContainerHigh

                StateLayer {
                    radius: choice.radius
                    color: choice.current ? Colours.palette.onPrimary : Colours.palette.onSurface
                    onClicked: PowerProfiles.profile = choice.modelData.profile
                }

                Column {
                    id: inside

                    anchors.centerIn: parent
                    spacing: Tokens.spacing.extraSmall

                    MaterialIcon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: choice.modelData.icon
                        fill: choice.current ? 1 : 0
                        color: choice.current ? Colours.palette.onPrimary : Colours.palette.onSurfaceVariant
                    }

                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: choice.modelData.label
                        color: choice.current ? Colours.palette.onPrimary : Colours.palette.onSurface
                        font: Tokens.font.body.small
                    }
                }
            }
        }
    }

    StyledText {
        visible: PowerProfiles.degradationReason !== PerformanceDegradationReason.None
        text: PowerProfiles.degradationReason === PerformanceDegradationReason.HighTemperature ? "Slowed down: the computer is too hot" : "Slowed down: the computer is on a lap"
        color: Colours.palette.error
        font: Tokens.font.body.small
    }
}
