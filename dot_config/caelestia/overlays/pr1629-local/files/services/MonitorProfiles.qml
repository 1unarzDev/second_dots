pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.utils

// Saved monitor layouts (local overlay, not upstream).
//
// Writes ${Paths.state}/monitor-profiles.json, which Hyprland reads at login,
// on hotplug and on config reload (~/.config/caelestia/monitor-layout.lua).
// The format is documented at the top of that file; keep the two in step.
Singleton {
    id: root

    readonly property int block: 10

    property var db: ({
            version: 1,
            profiles: ({})
        })

    // Same rule as M.ids in monitor-layout.lua: the description, or
    // "<desc>@<connector>" when two connected panels share one.
    function idsFor(mons: var): var {
        const count = ({});
        for (const m of mons) {
            const d = m.description ?? "";
            count[d] = (count[d] ?? 0) + 1;
        }
        const out = ({});
        for (const m of mons) {
            const d = m.description ?? "";
            out[m.name] = d === "" || count[d] > 1 ? `${d}@${m.name}` : d;
        }
        return out;
    }

    function topologyKey(ids: var): string {
        return Object.values(ids).sort().join("\n");
    }

    function currentProfile(): var {
        const ids = root.idsFor(Monitors.sourceMonitors());
        return root.db.profiles?.[root.topologyKey(ids)] ?? null;
    }

    // Monitors are numbered left to right, the same as M.order in
    // monitor-layout.lua. Monitor N owns workspaces (N-1)*10+1 .. N*10.
    function monitorNumber(name: string): int {
        const ordered = Monitors.arrangedMonitors().slice().sort((a, b) => (a.x - b.x) || (a.y - b.y) || (a.name < b.name ? -1 : 1));
        return ordered.findIndex(m => m.name === name) + 1;
    }

    function workspaceRange(name: string): string {
        const n = root.monitorNumber(name);
        if (n < 1)
            return "";
        return `${(n - 1) * root.block + 1}–${n * root.block}`;
    }

    // `specs` as built by Monitors.specFor: names, not ids
    function save(specs: var): void {
        const mons = Monitors.sourceMonitors();
        const ids = root.idsFor(mons);
        const monitors = [];
        for (const s of specs) {
            const id = ids[s.name];
            if (!id)
                continue;
            if (s.disabled) {
                monitors.push({
                    id: id,
                    disabled: true
                });
                continue;
            }
            monitors.push({
                id: id,
                disabled: false,
                mirror: s.mirror ? (ids[s.mirror] ?? "") : "",
                mode: `${s.resolution}@${Number(s.refreshRate).toFixed(3)}`,
                position: `${Math.round(s.x)}x${Math.round(s.y)}`,
                scale: s.scale,
                transform: s.transform
            });
        }
        if (monitors.length === 0)
            return;

        const key = root.topologyKey(ids);
        const previous = root.db.profiles?.[key] ?? ({});
        const profile = {
            updated: Math.floor(Date.now() / 1000),
            monitors: monitors,
            // Where each display sat the last time nothing was mirrored or
            // off, so the Extend preset can put it back
            extended: previous.extended ?? ({})
        };
        if (monitors.every(m => !m.disabled && !m.mirror))
            profile.extended = root.positionsOf(monitors);

        root.db.profiles = Object.assign({}, root.db.profiles ?? ({}));
        root.db.profiles[key] = profile;
        root.write();
    }

    // Remember the live extended arrangement before a preset replaces it
    function rememberExtended(): void {
        const mons = Monitors.sourceMonitors();
        if (mons.some(m => m.disabled || Monitors.isMirroring(m)))
            return;
        const ids = root.idsFor(mons);
        const key = root.topologyKey(ids);
        // Not a kept layout: never let this become the newest one Hyprland
        // picks at login
        const profile = Object.assign({
            updated: 0,
            monitors: []
        }, root.db.profiles?.[key] ?? ({}));
        const positions = ({});
        for (const m of mons)
            positions[ids[m.name]] = {
                x: Math.round(m.x ?? 0),
                y: Math.round(m.y ?? 0)
            };
        profile.extended = positions;
        root.db.profiles = Object.assign({}, root.db.profiles ?? ({}));
        root.db.profiles[key] = profile;
        root.write();
    }

    // Saved extended position of a connected monitor, or null
    function extendedPosition(name: string): var {
        const ids = root.idsFor(Monitors.sourceMonitors());
        return root.currentProfile()?.extended?.[ids[name]] ?? null;
    }

    function positionsOf(monitors: var): var {
        const out = ({});
        for (const m of monitors) {
            const parts = m.position.split("x").map(Number);
            out[m.id] = {
                x: parts[0],
                y: parts[1]
            };
        }
        return out;
    }

    function write(): void {
        storage.setText(JSON.stringify(root.db, null, 2));
    }

    FileView {
        id: storage

        path: `${Paths.state}/monitor-profiles.json`
        printErrors: false
        atomicWrites: true
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                if (parsed && typeof parsed === "object") {
                    parsed.profiles = parsed.profiles ?? ({});
                    root.db = parsed;
                }
            } catch (e) {
                console.warn("MonitorProfiles: ignoring unreadable", path, e);
            }
        }
    }
}
