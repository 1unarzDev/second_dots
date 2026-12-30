pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T
import Quickshell
import Caelestia
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.containers
import qs.components.controls
import qs.services
import qs.modules.bar.popouts
import qs.modules.dashboard.dash

// The Super+Space menu: a row of tiles, and above it the bar's popout for the
// tile that is open. The keyboard stays on this item; the walker moves inside
// the popouts. Only the password of a network takes it away.
Item {
    id: root

    required property ScreenState screenState
    required property real maxHeight

    readonly property int padding: Tokens.padding.large
    readonly property bool typing: popoutState.currentName === "wirelesspassword"
    readonly property var pageTile: SpaceMenu.tiles.find(t => t.id === page) ?? null
    property string page // Kept while closing
    property int tile
    property var pointer: null // Where the mouse was when it last counted, in the window
    property bool keysLast // The keys moved the selection after the mouse did

    readonly property string hint: {
        if (!pageTile)
            return "";
        const own = {
            audio: "Space on the volume mutes",
            calendar: "←→ month  ·  ↑↓ year  ·  Enter today",
            tray: !view.item?.item && view.item?.items?.length ? "Enter opens  ·  → its menu" : ""
        }[page];
        if (typing)
            return "Enter connects  ·  Esc back";
        return [own, pageTile.full ? `${pageTile.letter}  ${pageTile.full}` : "", "Esc back"].filter(t => t).join("  ·  ");
    }

    function sync(): void {
        const name = screenState.launcherView;
        if (!screenState.launcher || !name.startsWith("menu"))
            return;
        page = name.slice(5);
        if (pageTile)
            tile = SpaceMenu.tiles.indexOf(pageTile);
        popoutState.currentName = page === "wifi" ? "network" : page;
        popoutState.hasCurrent = true;
        screenState.dashboardDate = new Date();
        walker.start();
        flick.contentY = 0;
        forceActiveFocus();
    }

    // Tiles slide under a resting mouse when the panel grows; see ShareContent
    function hover(index: int, at: point): void {
        const way = pointer ? Math.hypot(at.x - pointer.x, at.y - pointer.y) : 0;
        if (!pointer)
            pointer = at;
        if (way < (keysLast ? 12 : 1))
            return;
        pointer = at;
        keysLast = false;
        if (!page)
            tile = index;
    }

    function open(item: var): void {
        if (item.id === page)
            SpaceMenu.runFull(screenState, page);
        else
            SpaceMenu.run(screenState, item.id);
    }

    function back(): void {
        if (page === "tray" && view.item?.back())
            return;
        if (page)
            screenState.launcherView = "menu";
        else
            screenState.launcher = false;
    }

    function move(dx: int, dy: int): void {
        keysLast = true;
        if (!page) {
            if (dx)
                tile = Math.max(0, Math.min(SpaceMenu.tiles.length - 1, tile + dx));
            else if (dy < 0)
                open(SpaceMenu.tiles[tile]);
        } else if (page === "calendar") {
            const at = screenState.dashboardDate;
            screenState.dashboardDate = new Date(at.getFullYear() + dy, at.getMonth() + dx, 1);
        } else if (!walker.move(dx, dy) && page === "tray") {
            if (dx < 0)
                view.item.back();
            else if (dx > 0 && !view.item.item)
                view.item.show(walker.place?.trayItem ?? null);
        }
    }

    function activate(): void {
        keysLast = true;
        if (!page)
            open(SpaceMenu.tiles[tile]);
        else if (page === "calendar")
            screenState.dashboardDate = new Date();
        else
            walker.activate();
    }

    implicitWidth: Math.max(tiles.implicitWidth, 420) + padding * 2
    implicitHeight: column.implicitHeight + padding + column.anchors.bottomMargin
    focus: true

    Component.onCompleted: sync()

    Keys.onPressed: event => {
        if (typing) {
            // Tab would leave the password
            event.accepted = event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab;
            return;
        }
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
            return;
        event.accepted = true;
        switch (event.key) {
        case Qt.Key_Left:
        case Qt.Key_H:
            return move(-1, 0);
        case Qt.Key_Right:
        case Qt.Key_L:
            return move(1, 0);
        case Qt.Key_Up:
        case Qt.Key_K:
            return move(0, -1);
        case Qt.Key_Down:
        case Qt.Key_J:
            return move(0, 1);
        case Qt.Key_Tab:
        case Qt.Key_Backtab:
            const by = event.key === Qt.Key_Backtab || event.modifiers & Qt.ShiftModifier ? -1 : 1;
            keysLast = true;
            if (!page)
                tile = (tile + by + SpaceMenu.tiles.length) % SpaceMenu.tiles.length;
            else if (page === "calendar")
                move(by, 0);
            else
                walker.step(by);
            return;
        }
        // A key still held from the last action never does the next one
        if (event.isAutoRepeat)
            return;
        switch (event.key) {
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            return activate();
        case Qt.Key_Escape:
            return back();
        }
        const item = SpaceMenu.tiles.find(t => t.letter === event.text.toUpperCase());
        if (item)
            open(item);
        else
            event.accepted = false;
    }

    Connections {
        function onLauncherChanged(): void {
            if (root.screenState.launcher) {
                root.pointer = null;
                root.keysLast = true;
                root.tile = 0;
                root.sync();
            } else {
                root.screenState.launcherView = "";
            }
        }

        function onLauncherViewChanged(): void {
            root.sync();
        }

        function onSessionChanged(): void {
            if (!root.screenState.session)
                root.forceActiveFocus();
        }

        target: root.screenState
    }

    // Switches, radio buttons and sliders take the keyboard when clicked
    Connections {
        function onActiveFocusItemChanged(): void {
            if (root.Window.activeFocusItem instanceof T.Control && !root.typing)
                root.forceActiveFocus();
        }

        target: root.Window.window
    }

    PopoutState {
        id: popoutState

        onDetachRequested: SpaceMenu.runFull(root.screenState, root.page)
        onHasCurrentChanged: {
            if (!hasCurrent)
                root.screenState.launcher = false;
        }
        onCurrentNameChanged: {
            if (currentName === "network")
                root.forceActiveFocus();
        }
    }

    Column {
        id: column

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: root.padding
        anchors.bottomMargin: CUtils.clamp(root.padding - Config.border.thickness, 0, root.padding)
        spacing: Tokens.spacing.medium

        StyledFlickable {
            id: flick

            readonly property real room: root.maxHeight - tiles.implicitHeight - hintText.implicitHeight - root.padding * 4

            width: parent.width
            height: Math.min(contentHeight, room)
            visible: height > 0
            contentHeight: root.page ? view.implicitHeight + root.padding : 0
            interactive: contentHeight > room
            clip: true

            Loader {
                id: view

                anchors.horizontalCenter: parent.horizontalCenter
                y: root.padding / 2
                sourceComponent: ({
                        wifi: wifiPage,
                        bluetooth: bluetoothPage,
                        audio: audioPage,
                        calendar: calendarPage,
                        power: powerPage,
                        tray: trayPage
                    })[root.page] ?? null
                onLoaded: appear.restart()

                Anim {
                    id: appear

                    target: view
                    property: "opacity"
                    from: 0
                    to: 1
                    type: Anim.DefaultEffects
                }
            }

            Behavior on height {
                enabled: root.screenState.launcher

                Anim {}
            }
        }

        StyledText {
            id: hintText

            width: parent.width
            visible: !!root.hint
            text: root.hint
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            color: Colours.palette.onSurfaceVariant
            font: Tokens.font.body.small
        }

        Row {
            id: tiles

            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Tokens.spacing.extraSmall

            Repeater {
                model: SpaceMenu.tiles

                Tile {
                    current: !root.page && root.tile === index
                    open: root.page === modelData.id
                    onHovered: at => root.hover(index, at)
                    onClicked: root.open(modelData)
                }
            }
        }
    }

    Walker {
        id: walker

        area: view
        visible: !!root.page && !root.typing && root.page !== "calendar"
        onSlid: direction => {
            if (direction > 0)
                Audio.incrementVolume();
            else if (direction < 0)
                Audio.decrementVolume();
            else if (Audio.sink?.audio)
                Audio.sink.audio.muted = !Audio.muted;
        }
        onMoved: {
            const gap = root.padding;
            const y = view.y + last.y;
            if (y - gap < flick.contentY)
                flick.contentY = Math.max(0, y - gap);
            else if (y + last.height + gap > flick.contentY + flick.room)
                flick.contentY = Math.min(flick.contentHeight - flick.room, y + last.height + gap - flick.room);
        }
    }

    Component {
        id: wifiPage

        Item {
            implicitWidth: root.typing ? password.implicitWidth : networks.width
            implicitHeight: root.typing ? password.implicitHeight : networks.implicitHeight

            Network {
                id: networks

                visible: !root.typing
                popouts: popoutState
            }

            // Upstream leaves a network connecting, and off, when its password is cancelled
            Connections {
                function onTypingChanged(): void {
                    if (!root.typing)
                        networks.connectingToSsid = "";
                }

                target: root
            }

            Loader {
                id: password

                active: root.typing
                sourceComponent: WirelessPassword {
                    popouts: popoutState
                    network: networks.passwordNetwork
                }
            }
        }
    }

    Component {
        id: bluetoothPage

        Bluetooth {
            popouts: popoutState
        }
    }

    Component {
        id: audioPage

        AudioPopout {
            popouts: popoutState
        }
    }

    Component {
        id: calendarPage

        Item {
            implicitWidth: 340
            implicitHeight: calendar.implicitHeight

            Calendar {
                id: calendar

                screenState: root.screenState
            }
        }
    }

    Component {
        id: powerPage

        Battery {}
    }

    Component {
        id: trayPage

        TrayPage {
            popouts: popoutState
            onChanged: place => {
                walker.start();
                walker.go(place);
            }
        }
    }
}
