pragma Singleton

import QtQuick
import Quickshell
import Quickshell.WindowManager

// the workspaces of a screen as the bar shows them
Singleton {
    id: root

    readonly property var niriIcons: ({
        main: "󰞷",
        pim: "󰆎",
        chat: "󰭹",
        scratch: "󰀻",
        music: "󰎆"
    })
    readonly property var hyprlandIcons: ({
        "1": "󰞷",
        "2": "󰈹",
        "3": "󰺻",
        "4": "󰭹",
        "5": "󰙯",
        "6": "󰭻",
        "7": "󱧶",
        "9": "󰎆",
        "10": "󰠮"
    })

    function order(set) {
        const c = set.coordinates;
        return c.length ? c[c.length - 1] : Number(set.name) || 0;
    }

    function of(screen) {
        const list = WindowManager.screenProjection(screen)?.windowsets ?? [];
        const out = [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].shouldDisplay && list[i].name !== "park") out.push(list[i]);
        }
        return out.sort((a, b) => order(a) - order(b));
    }

    function icon(set) {
        return (Niri.active ? niriIcons : hyprlandIcons)[set.name] ?? "󰝥";
    }

    // niri scrolls through its workspaces by itself
    function step(steps) {
        if (!Tools.hyprctl || !Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")) return;
        const dir = steps > 0 ? "e+1" : "e-1";
        Quickshell.execDetached([Tools.hyprctl, "dispatch", `hl.dsp.focus({ workspace = "${dir}" })`]);
    }

    function number(set) {
        const c = set.coordinates;
        return Niri.active && c.length ? String(c[c.length - 1] + 1) : set.name;
    }
}
