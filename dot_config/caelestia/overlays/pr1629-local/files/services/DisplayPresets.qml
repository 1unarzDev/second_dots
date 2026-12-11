pragma Singleton

import QtQuick
import Quickshell
import qs.services

// One-click display modes (local overlay, not upstream). Each preset is sent
// as one batch through Monitors.apply, so it gets the usual Keep/Revert
// countdown and a single undo point.
Singleton {
    id: root

    // "extend", "mirror" or "only:<name>"
    readonly property string current: {
        const mons = Monitors.sourceMonitors();
        if (mons.some(m => Monitors.isMirroring(m)))
            return "mirror";
        const on = mons.filter(m => !(m.disabled ?? false));
        if (on.length === 1 && mons.length > 1)
            return `only:${on[0].name}`;
        return "extend";
    }

    readonly property bool available: Monitors.sourceMonitors().length > 1

    // Every display on with a place of its own. Uses where each one sat the
    // last time the desktop was extended, else lines them up left to right.
    function extend(): void {
        const mons = Monitors.sourceMonitors();
        const rects = [];
        let nextX = 0;
        for (const mon of mons) {
            const size = Monitors.logicalSize(mon);
            const saved = MonitorProfiles.extendedPosition(mon.name);
            rects.push({
                id: mon.id,
                name: mon.name,
                x: saved ? saved.x : nextX,
                y: saved ? saved.y : 0,
                w: size.w,
                h: size.h
            });
            nextX += size.w;
        }
        if (rects.length === 0)
            return;
        Monitors.solveLayout(rects, rects[0].id, 0, 0, true);
        Monitors.apply(rects.map(r => Monitors.specFor(Monitors.findMonitorByName(r.name), {
                disabled: false,
                mirror: "",
                x: r.x,
                y: r.y
            })));
    }

    // Everything else shows a copy of `targetName`
    function mirror(targetName: string): void {
        const target = Monitors.findMonitorByName(targetName);
        if (!target)
            return;
        MonitorProfiles.rememberExtended();
        const specs = [Monitors.specFor(target, {
                disabled: false,
                mirror: "",
                x: 0,
                y: 0
            })];
        for (const mon of Monitors.sourceMonitors())
            if (mon.name !== targetName)
                specs.push(Monitors.specFor(mon, {
                    disabled: false,
                    mirror: targetName,
                    x: 0,
                    y: 0
                }));
        Monitors.apply(specs);
    }

    // Only `name` stays on
    function only(name: string): void {
        const keep = Monitors.findMonitorByName(name);
        if (!keep)
            return;
        MonitorProfiles.rememberExtended();
        // The display that stays on goes first, so there is never a moment
        // with nothing enabled
        const specs = [Monitors.specFor(keep, {
                disabled: false,
                mirror: "",
                x: 0,
                y: 0
            })];
        for (const mon of Monitors.sourceMonitors())
            if (mon.name !== name)
                specs.push(Monitors.specFor(mon, {
                    disabled: true
                }));
        Monitors.apply(specs);
    }
}
