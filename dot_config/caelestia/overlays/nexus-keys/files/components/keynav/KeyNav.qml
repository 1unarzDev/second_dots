pragma Singleton

import QtQuick
import Quickshell

// Keyboard movement in panels.
//
// A panel takes part by being a scope: an item with `keyPlace`, `keyBack()`
// and `Keys.onPressed: event => KeyNav.pressed(this, event)`. Everything inside
// it with a true `keyTarget` can be reached (each StateLayer and KeyTarget).
// Optional, on any item around the targets:
//   keyScope    false while a scope is off
//   keyGroup    up and down stay in it, and it remembers its place (keyPlace)
//   keyOneStop  Tab passes it in one step, like a scrolling list
//   keyShift(dx, dy)  Shift + arrows move what is here
// Menus, popups and dialogs call open() and close() and hold the keyboard
// in between.
Singleton {
    id: root

    property Item scope
    property Item place
    property bool ring // Shown from the first key until the next click
    property bool hoverPaused // Nothing is hovered until the pointer moves
    property point pointer
    property bool following // The page being loaded gets the keyboard
    property var modals: [] // { item, scope, back, close }

    property Item back // Where the keyboard was before take()
    property Item wanted // Being entered, but it has no targets yet
    property int tries
    property Item group
    property rect lastRect

    readonly property Item modal: modals.length ? modals[modals.length - 1].item : null

    function isInside(item: Item, ancestor: Item): bool {
        for (let p = item; p; p = p.parent)
            if (p === ancestor)
                return true;
        return false;
    }

    function scopeOf(item: Item): Item {
        for (let p = item; p; p = p.parent) {
            if (p.keyBack !== undefined && p.keyScope !== false)
                return p;
            const open = modals.find(m => m.item === p);
            if (open)
                return open.scope;
        }
        return null;
    }

    // The nearest ancestor with a true property of that name
    function around(item: Item, name: string): Item {
        for (let p = item?.parent; p && p !== scope; p = p.parent)
            if (p[name])
                return p;
        return null;
    }

    // Can be there, perhaps still fading in
    function present(item: Item): bool {
        return !!item?.keyTarget && item.visible && item.width >= 1 && item.height >= 1 && (!modal || isInside(item, modal));
    }

    function usable(item: Item): bool {
        if (!present(item))
            return false;
        for (let p = item; p; p = p.parent)
            if (p.opacity === 0)
                return false;
        return true;
    }

    function targets(item: Item, found: var): var {
        const out = found ?? [];
        if (!item || !item.visible || !item.enabled || item.opacity === 0)
            return out;
        if (item.keyTarget && item.width >= 1 && item.height >= 1)
            out.push(item);
        // A list creates its rows in any order
        const kids = item.parent?.itemAtIndex ? [...item.children].sort((a, b) => a.y - b.y || a.x - b.x) : item.children;
        for (let i = 0; i < kids.length; i++)
            targets(kids[i], out);
        return out;
    }

    function rectOf(item: Item): rect {
        return item.mapToItem(null, 0, 0, item.width, item.height);
    }

    function go(item: Item): void {
        if (!item)
            return;
        wanted = null;
        place = item;
        group = around(item, "keyGroup");
        if (scope)
            scope.keyPlace = item;
        if (group)
            group.keyPlace = item;
        item.forceActiveFocus();
        reveal(item);
        lastRect = rectOf(item);
        if (group)
            group.keyRect = lastRect;
    }

    // Scroll every list and page around an item so that all of it shows
    function reveal(item: Item): void {
        for (let p = item.parent; p; p = p.parent) {
            if (p.flickableDirection === undefined || !p.contentItem || p.contentHeight + p.topMargin + p.bottomMargin <= p.height)
                continue;
            const at = item.mapToItem(p.contentItem, 0, 0, item.width, item.height);
            const gap = Math.min(p.height / 5, 60);
            let y = p.contentY;
            if (at.y + at.height + gap > y + p.height)
                y = at.y + at.height + gap - p.height;
            if (at.y - gap < y)
                y = at.y - gap;
            scrollTo(p, y);
        }
    }

    function scrollTo(view: Item, y: real): void {
        const top = view.originY - view.topMargin;
        const to = Math.max(top, Math.min(view.originY + view.contentHeight + view.bottomMargin - view.height, y));
        if (Math.abs(to - view.contentY) < 1)
            return;
        view.cancelFlick();
        view.contentY = to;
    }

    // Past the last target there can still be something to read
    function scroll(direction: int): void {
        for (let p = place?.parent; p && p !== scope; p = p.parent)
            if (p.flickableDirection !== undefined)
                return scrollTo(p, p.contentY + direction * p.height / 3);
    }

    // Put the keyboard inside an item: on the place it had there, else on its
    // current entry, else on the first one. Pages and dialogs load late, so
    // this tries for a while.
    function enter(item: Item): void {
        wanted = item;
        tries = 40;
        tryEnter();
    }

    function tryEnter(): void {
        const item = wanted;
        if (!item)
            return;
        const typing = field(item);
        if (typing && isInside(typing, item)) { // A page that starts in a field
            wanted = null;
            return;
        }
        const all = targets(item);
        const best = all.find(t => t.keyCurrent) ?? (usable(item.keyPlace) ? item.keyPlace : item.keyRect ? nearest(all, item.keyRect) : (item.flickable ? targets(item.flickable)[0] : null) ?? all[0]);
        // A page can begin with its back button while the rest is loading
        if (best && (tries < 30 || !item.flickable || isInside(best, item.flickable)))
            go(best);
        else if (--tries <= 0) {
            wanted = null;
            recover();
        }
    }

    function start(newScope: Item, item: Item): void {
        scope = newScope;
        place = back = group = null;
        modals = modals.filter(m => m.scope !== newScope);
        lastRect = rectOf(item);
        newScope.forceActiveFocus();
        enter(item);
    }

    // A page appeared in a scope. One chosen from the side stays beside the
    // keyboard, unless it was entered (following).
    function shown(page: Item, always: bool): void {
        if (!page || scopeOf(page) !== scope || !(always || following || !wanted && !usable(place)))
            return;
        following = false;
        if (modal)
            modals[modals.length - 1].back = null;
        else
            enter(page);
    }

    // An item that needs an answer appeared: go there, and return afterwards
    function take(item: Item): void {
        if (!item || scopeOf(item) !== scope)
            return;
        if (modals.length) {
            back = modals[0].back;
            modals[0].back = item;
        } else {
            back = place;
            go(item);
        }
    }

    function open(item: Item, from: Item, close: var): void {
        const s = scopeOf(from);
        if (!s || modals.some(m => m.item === item))
            return;
        if (s !== scope) {
            scope = s;
            place = s.keyPlace;
        }
        modals = [...modals, { item, scope: s, back: place, close }];
        enter(item);
    }

    function close(item: Item): void {
        const at = modals.findIndex(m => m.item === item);
        if (at < 0)
            return;
        const to = modals[at].back;
        modals = modals.slice(0, at);
        wanted = null;
        if (present(to) && to.enabled)
            go(to);
        else
            recover();
    }

    // The place went away
    function recover(): void {
        if (present(place) || wanted || !scope || modal)
            return;
        if (usable(back))
            return go(back);
        const near = nearest(targets(group), lastRect) ?? nearest(targets(scope), lastRect);
        if (near)
            go(near);
    }

    function nearest(list: var, from: rect): Item {
        const far = t => {
            const r = rectOf(t);
            return Math.abs(r.y + r.height / 2 - from.y - from.height / 2) * 3 + Math.abs(r.x + r.width / 2 - from.x - from.width / 2);
        };
        return list.sort((a, b) => far(a) - far(b))[0] ?? null;
    }

    // The text field being typed in, in the window of an item
    function field(item: Item): Item {
        const active = item?.Window.activeFocusItem ?? null;
        return active?.cursorPosition !== undefined && active.activeFocus ? active : null;
    }

    function leave(typing: Item): void {
        let own = null;
        for (let p = typing, i = 0; p && !own && i < 3; p = p.parent, i++) {
            p.focus = false;
            own = targets(p)[0];
        }
        go(own ?? place);
    }

    // Keys of a text field, before it sees them
    function fieldPressed(typing: Item, event: var): void {
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier) || !scopeOf(typing))
            return;
        switch (event.key) {
        case Qt.Key_Return:
        case Qt.Key_Enter:
            event.accepted = event.isAutoRepeat;
            if (!event.isAutoRepeat)
                Qt.callLater(() => {
                    if (typing?.activeFocus)
                        leave(typing);
                });
            return;
        case Qt.Key_Escape:
            event.accepted = true;
            if (!event.isAutoRepeat)
                leave(typing);
            return;
        case Qt.Key_Tab:
        case Qt.Key_Backtab:
        case Qt.Key_Up:
        case Qt.Key_Down:
            leave(typing);
            ring = true;
            pressed(place, event);
        }
    }

    function pressed(item: Item, event: var): void {
        if (event.accepted || event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
            return;
        const from = scopeOf(item);
        if (!from)
            return;
        if (from !== scope) {
            scope = from;
            place = from.keyPlace;
            back = wanted = null;
        }

        const shift = event.modifiers & Qt.ShiftModifier;
        let dx = 0;
        let dy = 0;
        let act = "";
        switch (event.key) {
        case Qt.Key_Left:
        case Qt.Key_H:
            dx = -1;
            break;
        case Qt.Key_Right:
        case Qt.Key_L:
            dx = 1;
            break;
        case Qt.Key_Up:
        case Qt.Key_K:
            dy = -1;
            break;
        case Qt.Key_Down:
        case Qt.Key_J:
            dy = 1;
            break;
        case Qt.Key_Tab:
            act = shift ? "previous" : "next";
            break;
        case Qt.Key_Backtab:
            act = "previous";
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            act = "activate";
            break;
        case Qt.Key_Escape:
            act = "back";
            break;
        default:
            return;
        }

        event.accepted = true;
        hoverPaused = true;
        // A key still held from the last action never does the next one
        if (event.isAutoRepeat && (act === "activate" || act === "back"))
            return;
        if (act === "back") {
            if (modal)
                modals[modals.length - 1].close();
            else
                scope.keyBack();
            return;
        }
        if (wanted) {
            tries = 1;
            tryEnter();
        }
        if (!usable(place) || !place.activeFocus || !ring) {
            // Only show where the keyboard is
            ring = true;
            if (usable(place))
                go(place);
            else if (modal)
                enter(modal);
            else
                recover();
            return;
        }

        if (act === "activate")
            activate();
        else if (act)
            tab(act === "next" ? 1 : -1);
        else if (shift)
            carry(dx, dy);
        else if (dx && place.adjustable)
            place.adjusted(dx);
        else
            move(dx, dy);
    }

    function activate(): void {
        const item = place;
        item.keyActivate();
        // A Qt switch takes the focus when it is clicked
        if (place === item && !wanted && item?.enabled && !field(item))
            item.forceActiveFocus();
    }

    function carry(dx: int, dy: int): void {
        for (let p = place; p && p !== scope; p = p.parent)
            if (p.keyShift !== undefined)
                return p.keyShift(dx, dy);
    }

    // Lists that scroll take one Tab, the arrows move inside them
    function stopOf(item: Item): Item {
        for (let p = item.parent; p && p !== scope; p = p.parent)
            if (p.keyOneStop || (p.itemAtIndex && p.interactive))
                return p;
        return item;
    }

    function tab(direction: int): void {
        const all = targets(modal ?? scope);
        const own = stopOf(place);
        const at = all.indexOf(place);
        for (let i = 1; i < all.length; i++) {
            const next = all[(at + direction * i + all.length * 2) % all.length];
            const stop = stopOf(next);
            if (stop === own)
                continue;
            if (stop === next)
                return go(next);
            const inside = targets(stop);
            return go(inside.find(t => t.keyCurrent) ?? inside[0]);
        }
    }

    function move(dx: int, dy: int): void {
        const from = rectOf(place);
        const all = targets(modal ?? scope).filter(t => t !== place);
        const own = around(place, "keyGroup");
        const near = pick(all.filter(t => around(t, "keyGroup") === own), from, dx, dy);
        if (near)
            return go(near);

        // Out of the group, to one beside it
        const beside = r => dx || r.x < from.x + from.width && r.x + r.width > from.x;
        const other = pick(all.filter(t => around(t, "keyGroup") !== own && beside(rectOf(t))), from, dx, dy, true);
        const its = other ? around(other, "keyGroup") : null;
        if (its)
            enter(its);
        else if (other)
            go(other);
        else if (dy)
            scroll(dy);
    }

    function pick(list: var, from: rect, dx: int, dy: int, anyHeight: bool): Item {
        const e = 2; // Rows can touch or overlap a little
        const found = [];
        for (const item of list) {
            const r = rectOf(item);
            const inside = r.x >= from.x - e && r.x + r.width <= from.x + from.width + e && r.y >= from.y - e && r.y + r.height <= from.y + from.height + e;
            const gapX = Math.max(r.x - from.x - from.width, from.x - r.x - r.width);
            const gapY = Math.max(r.y - from.y - from.height, from.y - r.y - r.height);
            const middle = r.x + r.width / 2 - from.x - from.width / 2;
            if (dy) {
                const gap = dy > 0 ? r.y - from.y - from.height : from.y - r.y - r.height;
                if (gap >= -e)
                    found.push({ item, r, gap, off: Math.max(0, gapX) * 10 + Math.abs(middle) });
            } else if (inside && dx > 0) { // From a row to the buttons on it
                found.push({ item, r, gap: r.x - from.x - 1e5, off: 0 });
            } else if (anyHeight || gapY < -e) {
                const gap = dx > 0 ? r.x - from.x - from.width : from.x - r.x - r.width;
                const around = r.x <= from.x + e && r.x + r.width >= from.x + from.width - e && r.y <= from.y + e && r.y + r.height >= from.y + from.height - e;
                if (gap >= -e)
                    found.push({ item, r, gap, off: 0 });
                else if (around && dx < 0) // And back
                    found.push({ item, r, gap: 1e5, off: 0 });
            }
        }
        if (!found.length)
            return null;
        found.sort((a, b) => a.gap - b.gap);
        if (!dy)
            return found[0].item;
        // The next line up or down, and there what is closest sideways
        const first = found[0].r;
        const line = found.filter(f => dy > 0 ? f.r.y < first.y + first.height / 2 : f.r.y + f.r.height > first.y + first.height / 2);
        line.sort((a, b) => !!b.item.keyCurrent - !!a.item.keyCurrent || a.off - b.off || a.gap - b.gap);
        return line[0].item;
    }

    // Scrolling moves things under a resting pointer: that is not hovering
    function pointerAt(at: point): void {
        if (Math.abs(at.x - pointer.x) < 1 && Math.abs(at.y - pointer.y) < 1)
            return;
        pointer = at;
        hoverPaused = false;
    }

    // The mouse chose something: continue from there, without the ring
    function clicked(item: Item): void {
        hoverPaused = false;
        const s = scopeOf(item);
        if (!s)
            return;
        ring = false;
        scope = s;
        if (item.keyTarget) {
            place = s.keyPlace = item;
            group = around(item, "keyGroup");
            if (group)
                group.keyPlace = item;
            lastRect = rectOf(item);
        }
    }

    onPlaceChanged: if (!place)
        Qt.callLater(recover)

    Timer {
        running: !!root.wanted
        repeat: true
        interval: 40
        onTriggered: root.tryEnter()
    }

    Connections {
        function onVisibleChanged(): void {
            if (!root.place?.visible)
                Qt.callLater(root.recover);
        }

        // Some controls are off while they work
        function onEnabledChanged(): void {
            if (root.ring && root.usable(root.place) && root.place.enabled && !root.field(root.place))
                root.place.forceActiveFocus();
        }

        target: root.place
    }
}
