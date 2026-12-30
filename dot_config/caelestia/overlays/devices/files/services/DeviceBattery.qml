pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils

// Left, right and case of AirPods, from airpods-battery.service. BlueZ knows
// one battery for a device: the emptier earphone.
Singleton {
    id: root

    property var all: ({})

    // [{ name, short, level, charging, now }], empty for other devices. The case
    // only answers while it is open: until then it is the last known level (now: false)
    function parts(device: var): var {
        return device?.connected ? all[device.address] ?? [] : [];
    }

    function summary(device: var): string {
        const ears = parts(device).filter(p => p.now && p.short !== "Case");
        return ears.length ? ears.map(p => `${p.short} ${p.level}%`).join("  ") : Strings.percentOne(device.battery);
    }

    function reload(): void {
        file.reload();
    }

    FileView {
        id: file

        path: `${Quickshell.env("XDG_RUNTIME_DIR")}/airpods-battery.json`
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                root.all = JSON.parse(text());
            } catch (e) {} // Being written; the next change follows
        }
    }
}
