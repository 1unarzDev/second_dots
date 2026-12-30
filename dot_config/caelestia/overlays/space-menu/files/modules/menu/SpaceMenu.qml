pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.misc
import qs.services
import qs.utils
import qs.modules.nexus

// The entries of the Super+Space menu and what they do. The launcher lists them
// too. ScreenState.launcherView is "menu" for the tiles and "menu/ID" for a page.
Singleton {
    id: root

    // page: opens above the tiles; full: what the same letter then opens.
    // H, J, K and L move, so they are no letters here.
    readonly property var tiles: [
        { id: "wifi", letter: "W", label: "Wi-Fi", icon: "wifi", about: "Networks nearby, on and off", page: true, full: "Network settings" },
        { id: "bluetooth", letter: "B", label: "Bluetooth", icon: "bluetooth", about: "Connect devices, on and off", page: true, full: "Bluetooth settings" },
        { id: "audio", letter: "A", label: "Audio", icon: "volume_up", about: "Volume, output and input", page: true, full: "Audio settings" },
        { id: "calendar", letter: "C", label: "Calendar", icon: "calendar_month", about: "The month", page: true, full: "Dashboard" },
        { id: "power", letter: "P", label: "Power", icon: "bolt", about: "Battery and power profile", page: true, full: "Log out or turn off" },
        { id: "tray", letter: "T", label: "Tray", icon: "widgets", about: "Apps in the tray and their menus", page: true },
        { id: "phone", letter: "X", label: "Phone", icon: "smartphone", about: "Send to the phone, and what came from it" },
        { id: "clipboard", letter: "V", label: "Clipboard", icon: "content_paste", about: "Everything copied" },
        { id: "displays", letter: "D", label: "Displays", icon: "monitor", about: "Arrange and scale monitors" },
        { id: "settings", letter: "S", label: "Settings", icon: "settings", about: "All settings" }
    ]

    // Shows the state where there is one
    function icon(tile: var): string {
        switch (tile.id) {
        case "wifi":
            return !Nmcli.wifiEnabled ? "wifi_off" : Nmcli.active ? Icons.getNetworkIcon(Nmcli.active.strength) : "wifi";
        case "bluetooth":
            return !Bluetooth.defaultAdapter?.enabled ? "bluetooth_disabled" : Bluetooth.devices.values.some(d => d.connected) ? "bluetooth_connected" : "bluetooth";
        case "audio":
            return Icons.getVolumeIcon(Audio.volume, Audio.muted);
        case "power":
            return UPower.displayDevice.isLaptopBattery ? Icons.getBatteryIcon(UPower.displayDevice.percentage, !UPower.onBattery) : tile.icon;
        default:
            return tile.icon;
        }
    }

    function run(state: ScreenState, id: string): void {
        if (id === "displays")
            nexus(state, "monitor");
        else if (id === "settings")
            nexus(state, "");
        else
            state.launcherView = id === "phone" || id === "clipboard" ? id : `menu/${id}`;
    }

    function runFull(state: ScreenState, id: string): void {
        const page = { wifi: "wifi", bluetooth: "devices_other", audio: "volume_up" }[id];
        if (page) {
            nexus(state, page);
        } else if (id === "calendar") {
            state.launcher = false;
            state.dashboardTab = 0;
            state.dashboard = true;
        } else if (id === "power") {
            state.launcher = false;
            state.session = true;
        }
    }

    // The settings window, on the page with that icon ("" = as it is)
    function nexus(state: ScreenState, icon: string): void {
        state.launcher = false;
        const open = Hypr.toplevels.values.find(t => t.title.startsWith("Nexus"));
        open?.wayland?.activate();
        if (icon && typeof WindowFactory.openPage === "function") // qmllint disable missing-property
            WindowFactory.openPage(icon); // From the overlay nexus-keys
        else if (icon)
            nexusPage.createObject(root, { page: PageRegistry.pages.findIndex(p => p.icon === icon) });
        else if (!open)
            WindowFactory.create();
    }

    Component {
        id: nexusPage

        FloatingWindow {
            id: win

            property int page

            color: Colours.tPalette.surface
            surfaceFormat.opaque: false
            implicitWidth: nexus.implicitWidth
            implicitHeight: nexus.implicitHeight
            minimumSize.width: contentItem.Tokens.sizes.nexus.minWidth
            minimumSize.height: contentItem.Tokens.sizes.nexus.minHeight
            contentItem.Config.screen: screen.name
            contentItem.Tokens.screen: screen.name
            title: `Nexus — ${PageRegistry.pages[nexus.nState.currentPageIdx].label}`

            onVisibleChanged: {
                if (!visible)
                    destroy();
            }

            Nexus {
                id: nexus

                anchors.fill: parent
                nState.screen: win.screen
                nState.isWindow: true
                nState.currentPageIdx: win.page
                onClose: win.destroy()
            }
        }
    }

    // page: "" for the tiles, or a page above them
    function toggle(page: string): void {
        const state = ShellState.forActive();
        if (!state || Hypr.hasFullscreenWindow(Hypr.focusedMonitor))
            return;
        const view = page ? `menu/${page}` : "menu";
        // Super+Space also closes it from one of its pages
        if (state.launcher && state.launcherView.startsWith(view)) {
            state.launcher = false;
        } else {
            state.launcherView = view;
            state.launcher = true;
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "menu"
        description: "Toggle the menu"
        onPressed: root.toggle("")
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "menuAudio"
        description: "Toggle the audio page of the menu"
        onPressed: root.toggle("audio")
    }
}
