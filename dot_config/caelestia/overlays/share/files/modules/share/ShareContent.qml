pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.containers
import qs.components.controls

Item {
    id: root

    required property ScreenState screenState
    required property real maxHeight

    readonly property int padding: Tokens.padding.large
    readonly property bool phone: tab === "phone"
    property string tab: "clipboard" // Kept while closing
    property bool moved // Until a row is chosen, the first one stays selected
    property var pointer: null // Where the mouse was when it last counted, in the window
    property bool keysLast // The keys moved the selection after the mouse did

    readonly property var selected: rows[list.currentIndex]
    readonly property string hint: {
        const does = { copy: "copies", open: "opens", save: "saves", send: "sends to the phone" };
        if (!selected)
            return "";
        if (selected.run)
            return "Enter to choose";
        return [["Enter", selected.enter], ...(selected.clip ? [["Shift+Enter", selected.shift]] : [["Ctrl+C", "copy"], ["Ctrl+O", "open"], ["Ctrl+S", "save"]])].filter((k, i) => selected.actions.includes(k[1]) && (!i || k[1] !== selected.enter)).map(k => `${k[0]} ${does[k[1]]}`).join("  ·  ");
    }

    readonly property var rows: {
        const words = search.text.toLowerCase().split(/\s+/).filter(w => w);
        const wanted = text => words.every(w => text.toLowerCase().includes(w));
        if (!phone)
            return Share.clips.filter(c => wanted(c.image ? `picture image ${c.image}` : c.text)).slice(0, 200).map(clipRow);
        const sent = Share.items.filter(i => wanted(`${i.text ?? i.name} ${i.items?.map(f => f.name).join(" ") ?? ""} ${i.device}`)).map(itemRow);
        return words.length ? sent : [...sendRows(), ...sent];
    }

    function clipRow(c: var): var {
        const lines = c.text.split("\n");
        return {
            key: `c${c.id}`,
            id: c.id,
            clip: true,
            icon: /^https?:\/\/\S+$/.test(c.text) ? "link" : /^file:\/\//.test(c.text) ? "draft" : "notes",
            title: c.image ? "Picture" : lines[0],
            sub: c.image,
            clipThumb: c.image ? c.id : "",
            enter: "copy",
            shift: "send",
            actions: ["copy", "send", "remove"]
        };
    }

    function sendRows(): var {
        const now = Share.clips[0];
        return [
            { key: "clipboard", icon: "send_to_mobile", main: true, title: "Send the clipboard", sub: now ? (now.image ? `Picture  ·  ${now.image}` : now.text) : "It is empty", run: [], actions: [] },
            { key: "pick", icon: "folder_open", main: true, title: "Choose files", sub: "Space marks, Enter sends  ·  ' and a letter for another computer", run: ["pick"], actions: [] },
            { key: "shot", icon: "screenshot_region", main: true, title: "Send part of the screen", sub: "Drag, or click a window", run: ["shot"], actions: [] }
        ];
    }

    function itemRow(i: var): var {
        const text = i.kind === "text";
        const group = i.kind === "group";
        const when = new Date(i.at);
        const today = when.toDateString() === new Date().toDateString();
        const size = i.size >= 1e6 ? `${(i.size / 1e6).toFixed(1)} MB` : `${Math.ceil(i.size / 1e3)} kB`;
        const who = i.device === Share.device ? "Sent" : `From ${i.device}`;
        return {
            key: `i${i.id}`,
            id: i.id,
            icon: group ? (i.mime ? "photo_library" : "folder_copy") : text ? (i.actions.includes("open") ? "link" : "notes") : i.mime.startsWith("video/") ? "movie" : i.mime.startsWith("image/") ? "image" : i.mime.startsWith("audio/") ? "music_note" : "draft",
            title: text ? i.text.trim().split("\n")[0] : i.name,
            sub: [who, Qt.formatDateTime(when, today ? "HH:mm" : "d MMM HH:mm"), ...(text ? [] : [size])].join("  ·  "),
            thumbs: i.pictures ?? [],
            enter: text ? "copy" : "open",
            shift: text ? "open" : "save",
            actions: [...i.actions, "remove"]
        };
    }

    function toFirst(): void {
        moved = false;
        keysLast = true;
        list.currentIndex = 0;
        list.positionViewAtBeginning();
    }

    // Rows also slide under a resting mouse; only a mouse that moves selects,
    // and after the keys it has to move further than a nudged desk
    function hover(index: int, at: point): void {
        const way = pointer ? Math.hypot(at.x - pointer.x, at.y - pointer.y) : 0;
        if (!pointer)
            pointer = at;
        if (way < (keysLast ? 12 : 1))
            return;
        pointer = at;
        keysLast = false;
        moved = true;
        list.currentIndex = index;
    }

    function move(by: int): void {
        moved = true;
        keysLast = true;
        wheelAnim.stop();
        list.currentIndex = Math.max(0, Math.min(list.count - 1, list.currentIndex + by));
        list.positionViewAtIndex(list.currentIndex, ListView.Contain);
    }

    function close(): void {
        screenState.launcher = false;
    }

    function activate(row: var, shift: bool): void {
        if (!row)
            return;
        if (row.run) {
            close();
            if (row.key === "shot")
                Share.shot();
            else
                Share.drop(row.run);
        } else {
            act(row, shift ? row.shift : row.enter);
        }
    }

    function activateAs(action: string): void {
        if (selected)
            act(selected, action);
    }

    function act(row: var, action: string): void {
        if (!row.actions.includes(action))
            return;
        if (action === "remove") {
            const at = list.currentIndex;
            moved = true;
            if (row.clip)
                Share.removeClip(row.id);
            else
                Share.removeItem(row.id);
            list.currentIndex = Math.min(at, list.count - 1);
            return;
        }
        close();
        if (!row.clip)
            Share.drop(["act", row.id, action]);
        else if (action === "copy")
            Share.copyClip(row.id);
        else
            Share.drop(["clip", row.id]);
    }

    function syncTab(): void {
        if (screenState.launcher && screenState.launcherView)
            tab = screenState.launcherView;
    }

    implicitWidth: Tokens.sizes.launcher.itemWidth + padding * 2
    implicitHeight: column.implicitHeight + padding + column.anchors.bottomMargin

    onTabChanged: {
        search.text = "";
        toFirst();
    }

    onRowsChanged: settle.restart()

    Timer {
        id: settle

        interval: 0
        onTriggered: {
            if (!root.moved)
                root.toFirst();
        }
    }

    Component.onCompleted: {
        syncTab();
        Share.open = true;
        search.forceActiveFocus();
    }
    Component.onDestruction: Share.open = false

    Connections {
        function onLauncherChanged(): void {
            Share.open = root.screenState.launcher;
            root.syncTab();
            if (root.screenState.launcher) {
                root.pointer = null;
                root.toFirst();
                search.forceActiveFocus();
            } else {
                root.screenState.launcherView = "";
            }
        }

        function onLauncherViewChanged(): void {
            root.syncTab();
        }

        function onSessionChanged(): void {
            if (!root.screenState.session)
                search.forceActiveFocus();
        }

        target: root.screenState
    }

    Column {
        id: column

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: root.padding
        anchors.bottomMargin: CUtils.clamp(root.padding - Config.border.thickness, 0, root.padding)
        spacing: Tokens.spacing.medium

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Tokens.spacing.small

            Repeater {
                model: [
                    { tab: "clipboard", icon: "content_paste", label: "Clipboard" },
                    { tab: "phone", icon: "smartphone", label: "Phone" }
                ]

                StyledRect {
                    id: chip

                    required property var modelData
                    readonly property bool active: root.tab === modelData.tab

                    implicitWidth: chipRow.implicitWidth + Tokens.padding.large * 2
                    implicitHeight: chipRow.implicitHeight + Tokens.padding.small * 2
                    radius: Tokens.rounding.full
                    color: active ? Colours.palette.secondaryContainer : "transparent"

                    StateLayer {
                        radius: Tokens.rounding.full
                        onClicked: root.screenState.launcherView = chip.modelData.tab
                    }

                    Row {
                        id: chipRow

                        anchors.centerIn: parent
                        spacing: Tokens.spacing.small

                        MaterialIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            text: chip.modelData.icon
                            fill: chip.active ? 1 : 0
                            color: chip.active ? Colours.palette.onSecondaryContainer : Colours.palette.onSurfaceVariant
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: chip.modelData.label
                            font: Tokens.font.body.medium
                            color: chip.active ? Colours.palette.onSecondaryContainer : Colours.palette.onSurfaceVariant
                        }
                    }
                }
            }
        }

        StyledListView {
            id: list

            readonly property real itemHeight: Tokens.sizes.launcher.itemHeight

            width: parent.width
            height: Math.min(itemHeight * 7, root.maxHeight - itemHeight * 4, Math.max(contentHeight, itemHeight))
            clip: true
            spacing: Tokens.spacing.extraSmall
            cacheBuffer: itemHeight

            model: ScriptModel {
                objectProp: "key"
                values: root.rows
            }

            // Three rows for a notch of a mouse wheel; touchpads scroll as usual
            WheelHandler {
                property real to

                acceptedDevices: PointerDevice.AllDevices // Qt calls a wheel a touchpad here
                onWheel: event => {
                    if (!event.angleDelta.y || event.angleDelta.y % 120) {
                        event.accepted = false;
                        return;
                    }
                    root.moved = true;
                    const from = wheelAnim.running ? to : list.contentY;
                    const end = list.originY + Math.max(0, list.contentHeight - list.height);
                    to = Math.max(list.originY, Math.min(end, from - event.angleDelta.y / 120 * list.itemHeight * 3));
                    wheelAnim.to = to;
                    wheelAnim.restart();
                }
            }

            NumberAnimation {
                id: wheelAnim

                target: list
                property: "contentY"
                duration: 140
                easing.type: Easing.OutCubic
            }

            // Only the keys move the list; following the mouse would fight the wheel
            onMovingChanged: {
                if (moving)
                    root.moved = true;
            }

            highlightFollowsCurrentItem: false
            highlight: StyledRect {
                radius: Tokens.rounding.large
                color: Colours.palette.onSurface
                opacity: 0.08
                y: list.currentItem?.y ?? 0
                implicitWidth: list.width
                implicitHeight: list.currentItem?.implicitHeight ?? 0

                Behavior on y {
                    Anim {}
                }
            }

            delegate: ShareRow {
                list: list
                onHovered: (index, at) => root.hover(index, at)
                onActivated: row => root.activate(row, false)
                onActed: (row, action) => root.act(row, action)
            }

            StyledScrollBar.vertical: StyledScrollBar {
                flickable: list
                onPressedChanged: root.moved = true
            }

            Behavior on height {
                enabled: root.screenState.launcher

                Anim {}
            }

            StyledText {
                anchors.centerIn: parent
                visible: list.count === 0
                text: search.text ? "Nothing matches" : "Nothing copied yet"
                font: Tokens.font.body.medium
                color: Colours.palette.onSurfaceVariant
            }
        }

        StyledText {
            width: parent.width
            visible: root.phone && !!Share.error
            text: Share.error
            color: Colours.palette.error
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }

        Repeater {
            model: root.phone ? Share.sending : []

            Column {
                id: upload

                required property var modelData
                readonly property real part: modelData.size ? modelData.done / modelData.size : 0

                width: column.width
                spacing: Tokens.spacing.extraSmall

                StyledText {
                    width: parent.width
                    text: upload.modelData.size ? `Sending ${upload.modelData.name}  ·  ${Math.floor(upload.part * 100)}%` : `Fetching ${upload.modelData.name}`
                    color: Colours.palette.onSurfaceVariant
                    elide: Text.ElideMiddle
                }

                StyledRect {
                    width: parent.width
                    implicitHeight: 4
                    radius: Tokens.rounding.full
                    color: Colours.palette.secondaryContainer

                    StyledRect {
                        width: parent.width * upload.part
                        height: parent.height
                        radius: Tokens.rounding.full
                        color: Colours.palette.primary
                    }
                }
            }
        }

        SearchBar {
            id: search

            width: parent.width
            topPadding: Math.round((Tokens.padding.medium + Tokens.padding.large) / 2)
            bottomPadding: topPadding
            placeholderText: root.hint ? `Search  ·  ${root.hint}` : "Search"

            onTextChanged: root.toFirst()

            Keys.onPressed: event => {
                const ctrl = event.modifiers & Qt.ControlModifier;
                const shift = event.modifiers & Qt.ShiftModifier;
                switch (event.key) {
                case Qt.Key_Return:
                case Qt.Key_Enter:
                    if (!event.isAutoRepeat)
                        root.activate(root.rows[list.currentIndex], !!shift);
                    break;
                case Qt.Key_Escape:
                    root.close();
                    break;
                case Qt.Key_Tab:
                case Qt.Key_Backtab:
                    root.screenState.launcherView = root.phone ? "clipboard" : "phone";
                    break;
                case Qt.Key_Up:
                    root.move(-1);
                    break;
                case Qt.Key_Down:
                    root.move(1);
                    break;
                case Qt.Key_PageUp:
                    root.move(-6);
                    break;
                case Qt.Key_PageDown:
                    root.move(6);
                    break;
                case Qt.Key_C:
                    // Marked search text is what Ctrl+C means then
                    if (!ctrl || shift || selectedText)
                        return;
                    if (!event.isAutoRepeat)
                        root.activateAs("copy");
                    break;
                case Qt.Key_O:
                case Qt.Key_S:
                    if (!ctrl || shift)
                        return;
                    if (!event.isAutoRepeat)
                        root.activateAs(event.key === Qt.Key_S ? "save" : "open");
                    break;
                case Qt.Key_J:
                case Qt.Key_N:
                    if (!ctrl)
                        return;
                    root.move(1);
                    break;
                case Qt.Key_K:
                case Qt.Key_P:
                    if (!ctrl)
                        return;
                    root.move(-1);
                    break;
                case Qt.Key_Delete:
                    // Inside the text it still deletes text
                    if (cursorPosition < length || event.isAutoRepeat)
                        return;
                    root.act(root.rows[list.currentIndex] ?? { actions: [] }, "remove");
                    break;
                default:
                    return;
                }
                event.accepted = true;
            }
        }
    }

    DropArea {
        id: dropArea

        anchors.fill: parent
        keys: ["text/uri-list"]
        onDropped: event => {
            const paths = event.urls.map(u => u.toString()).filter(u => u.startsWith("file://")).map(u => decodeURIComponent(u.slice(7)));
            if (!paths.length)
                return;
            event.accept(Qt.CopyAction);
            root.screenState.launcherView = "phone";
            Share.drop(paths);
        }

        StyledRect {
            anchors.fill: parent
            anchors.margins: Tokens.padding.small
            visible: dropArea.containsDrag
            radius: Tokens.rounding.extraLarge
            color: Colours.palette.primaryContainer
            opacity: 0.92

            StyledText {
                anchors.centerIn: parent
                text: "Drop to send to the phone"
                font: Tokens.font.body.large
                color: Colours.palette.onPrimaryContainer
            }
        }
    }
}
