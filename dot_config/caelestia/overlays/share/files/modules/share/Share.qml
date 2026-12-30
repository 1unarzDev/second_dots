pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.components
import qs.services

// Clipboard history (cliphist) and phone transfers (the `drop` command).
// Nothing runs while the panel is closed.
Singleton {
    id: root

    readonly property string dropBin: `${Quickshell.env("HOME")}/.local/bin/drop`
    readonly property string thumbs: `${Quickshell.env("XDG_RUNTIME_DIR")}/caelestia-clips`

    property var clips: []
    property var items: []
    property var sending: []
    property string device
    property string error
    property bool open

    function refresh(): void {
        clipList.running = true;
        dropData.running = true;
    }

    function drop(args: list<string>): void {
        Quickshell.execDetached([dropBin, ...args]);
        if (open)
            soon.restart();
    }

    // The screen freezes at once, so the panel has to be gone by then
    function shot(): void {
        Quickshell.execDetached(["sh", "-c", "sleep 0.6; exec \"$1\" shot", "sh", dropBin]);
    }

    function copyClip(id: string): void {
        Quickshell.execDetached([dropBin, "reclip", id]);
    }

    function removeClip(id: string): void {
        clips = clips.filter(c => c.id !== id);
        Quickshell.execDetached(["sh", "-c", "printf '%s\\t\\n' \"$1\" | cliphist delete; rm -f \"$2/$1\"", "sh", id, thumbs]);
    }

    function removeItem(id: string): void {
        items = items.filter(i => i.id !== id);
        drop(["forget", id]);
    }

    onOpenChanged: {
        if (open)
            refresh();
    }

    Process {
        id: clipList

        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: root.clips = text.split("\n").filter(l => l.includes("\t")).map(line => {
                const tab = line.indexOf("\t");
                const text = line.slice(tab + 1);
                const image = /^\[\[ binary data (.+) (png|jpe?g|gif|webp|bmp) (\d+)x(\d+) \]\]$/.exec(text);
                return {
                    id: line.slice(0, tab),
                    text: text.trim(),
                    image: image ? `${image[3]} × ${image[4]}  ·  ${image[1]}` : ""
                };
            })
        }
    }

    Process {
        id: dropData

        command: [root.dropBin, "data"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    root.error = data.error ?? "";
                    root.sending = data.sending;
                    if (!data.error) {
                        root.items = data.items;
                        root.device = data.device;
                    }
                } catch (e) {
                    root.error = "The drop command did not answer";
                }
            }
        }
    }

    Process {
        id: dropSending

        command: [root.dropBin, "sending"]
        stdout: StdioCollector {
            onStreamFinished: {
                const before = root.sending.length;
                try {
                    root.sending = JSON.parse(text);
                } catch (e) {}
                if (root.sending.length < before)
                    dropData.running = true;
            }
        }
    }

    Timer {
        interval: 700
        repeat: true
        running: root.open && root.sending.length > 0
        onTriggered: dropSending.running = true
    }

    Timer {
        id: soon

        interval: 900
        onTriggered: dropData.running = true
    }

    IpcHandler {
        // Prints "no" when it cannot open, so that the caller can use another menu
        function toggle(tab: string): string {
            const state = ShellState.forActive();
            if (!state || !["clipboard", "phone"].includes(tab) || Hypr.hasFullscreenWindow(Hypr.focusedMonitor))
                return "no";
            if (state.launcher && state.launcherView === tab) {
                state.launcher = false;
            } else {
                state.launcherView = tab;
                state.launcher = true;
            }
            return "ok";
        }

        target: "share"
    }
}
