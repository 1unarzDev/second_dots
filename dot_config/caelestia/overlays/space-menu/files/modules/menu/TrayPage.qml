pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.utils
import qs.modules.bar.popouts

// The apps of the bar's tray, and the bar's own menus for them
Item {
    id: root

    required property PopoutState popouts
    property SystemTrayItem item // Whose menu is open

    readonly property var items: SystemTray.items.values.filter(i => i.status !== Status.Passive && !GlobalConfig.bar.tray.hiddenIcons.includes(i.id))

    signal changed(place: Item) // Other controls are here now

    function show(entry: SystemTrayItem): void {
        if (!entry?.hasMenu)
            return;
        item = entry;
        changed(null);
    }

    function use(entry: SystemTrayItem): void {
        if (entry.onlyMenu)
            return show(entry);
        entry.activate();
        popouts.hasCurrent = false;
    }

    // Out of a submenu, then out of the menu; false when in neither
    function back(): bool {
        if (!item)
            return false;
        if (menu.item?.depth > 1) {
            menu.item.pop();
            changed(null);
        } else {
            const row = rows.itemAt(items.indexOf(item));
            item = null;
            changed(row?.control ?? null);
        }
        return true;
    }

    implicitWidth: item ? menu.implicitWidth : 340
    implicitHeight: item ? menu.implicitHeight : list.implicitHeight

    Column {
        id: list

        width: parent.width
        visible: !root.item
        spacing: Tokens.spacing.extraSmall

        Repeater {
            id: rows

            model: root.items

            Item {
                id: row

                required property SystemTrayItem modelData
                readonly property alias control: control

                width: list.width
                implicitHeight: name.implicitHeight + Tokens.padding.medium * 2

                StateLayer {
                    id: control

                    readonly property SystemTrayItem trayItem: row.modelData

                    radius: Tokens.rounding.large
                    onClicked: root.use(row.modelData)
                }

                IconImage {
                    id: icon

                    anchors.left: parent.left
                    anchors.leftMargin: Tokens.padding.medium
                    anchors.verticalCenter: parent.verticalCenter
                    implicitSize: name.implicitHeight * 1.2
                    source: Icons.getTrayIcon(row.modelData.id, row.modelData.icon)
                }

                StyledText {
                    id: name

                    anchors.left: icon.right
                    anchors.right: more.left
                    anchors.margins: Tokens.spacing.medium
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.title || row.modelData.tooltipTitle || row.modelData.id
                    elide: Text.ElideRight
                }

                Item {
                    id: more

                    anchors.right: parent.right
                    anchors.rightMargin: Tokens.padding.small
                    anchors.verticalCenter: parent.verticalCenter
                    visible: row.modelData.hasMenu
                    implicitWidth: chevron.implicitWidth
                    implicitHeight: chevron.implicitHeight

                    MaterialIcon {
                        id: chevron

                        text: "chevron_right"
                        color: Colours.palette.onSurfaceVariant
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.show(row.modelData)
                    }
                }
            }
        }

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !root.items.length
            text: "No app is in the tray"
            color: Colours.palette.onSurfaceVariant
        }
    }

    Loader {
        id: menu

        active: !!root.item
        sourceComponent: TrayMenu {
            popouts: root.popouts
            trayItem: root.item.menu // qmllint disable incompatible-type
            onDepthChanged: root.changed(null)
        }
    }
}
