import QtQuick
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls

// Keyboard movement over content made for the mouse: the controls inside `area`
// are found when a key needs them, and used through their own click.
Item {
    id: root

    required property Item area
    property Item place
    property rect last // Where the place was, in the area; it can go away
    property int tries

    signal slid(direction: int)
    signal moved

    function isTarget(item: Item): bool {
        return item instanceof StateLayer || item instanceof StyledSwitch || item instanceof StyledRadioButton || item instanceof StyledSlider;
    }

    function targets(item: Item, found: var): var {
        const out = found ?? [];
        for (const child of item?.children ?? []) {
            if (!child.visible || !child.enabled)
                continue;
            if (!isTarget(child))
                targets(child, out);
            else if (child.width >= 1)
                out.push(child);
        }
        return out;
    }

    function usable(item: Item): bool {
        return !!item && item.visible && item.enabled;
    }

    function rectOf(item: Item): rect {
        return item.mapToItem(area, 0, 0, item.width, item.height);
    }

    function go(item: Item): void {
        if (!item)
            return;
        tries = 0;
        place = item;
        last = rectOf(item);
        moved();
    }

    // On a slider if there is one, else on the first control. Content appears
    // bit by bit, so look for a while
    function start(): void {
        place = null;
        last = Qt.rect(0, 0, 0, 0);
        tries = 25;
    }

    // True if there was nothing to do first
    function settle(): bool {
        if (usable(place))
            return true;
        go(nearest(targets(area)));
        return false;
    }

    function nearest(list: var): Item {
        const far = item => {
            const r = rectOf(item);
            return Math.abs(r.y + r.height / 2 - last.y - last.height / 2) * 3 + Math.abs(r.x + r.width / 2 - last.x - last.width / 2);
        };
        return list.sort((a, b) => far(a) - far(b))[0] ?? null;
    }

    function activate(): void {
        if (!settle())
            return;
        if (place instanceof StateLayer) {
            place.press(place.width / 2, place.height / 2);
            place.clicked(null);
        } else if (place instanceof StyledSlider) {
            slid(0);
        } else {
            place.click();
        }
    }

    function step(by: int): void {
        if (!settle())
            return;
        const all = targets(area);
        go(all[(all.indexOf(place) + by + all.length) % all.length]);
    }

    // False if there is nothing on that side
    function move(dx: int, dy: int): bool {
        if (!settle())
            return true;
        if (dx && place instanceof StyledSlider) {
            slid(dx);
            return true;
        }
        const from = rectOf(place);
        const midX = r => r.x + r.width / 2;
        const midY = r => r.y + r.height / 2;
        const sameLine = (a, b) => midY(a) > b.y && midY(a) < b.y + b.height || midY(b) > a.y && midY(b) < a.y + a.height;
        const all = targets(area).map(item => ({ item, r: rectOf(item) })).sort((a, b) => midX(a.r) - midX(b.r));
        const line = all.filter(t => sameLine(t.r, from));
        const at = line.findIndex(t => t.item === place);
        if (dx) {
            const next = line[at + dx];
            if (next)
                go(next.item);
            return !!next;
        }
        const beyond = all.filter(t => !line.includes(t) && (midY(t.r) - midY(from)) * dy > 0).sort((a, b) => (midY(a.r) - midY(b.r)) * dy);
        if (!beyond.length)
            return false;
        // The same place in the next line, not the closest one: below a switch
        // that would be the button that forgets a device
        const next = all.filter(t => beyond.includes(t) && sameLine(t.r, beyond[0].r));
        go(next[Math.min(at, next.length - 1)].item);
        return true;
    }

    Timer {
        running: root.tries > 0
        repeat: true
        interval: 40
        onTriggered: {
            root.tries--;
            const all = root.targets(root.area);
            if (!all.length)
                return;
            if (root.last.width) // A row went away: the one now there
                root.go(root.nearest(all));
            else
                root.go(all.find(t => t instanceof StyledSlider) ?? all[0]);
        }
    }

    // A row can go away under the keyboard
    onPlaceChanged: {
        if (!place && last.width)
            tries = 25;
    }

    Rectangle {
        parent: root.place
        anchors.fill: parent
        anchors.margins: -3
        visible: root.visible
        color: "transparent"
        border.color: Colours.palette.primary
        border.width: 2
        radius: root.place instanceof StateLayer ? root.place.radius + 3 : root.place instanceof StyledRadioButton ? Tokens.rounding.small : height / 2
    }
}
