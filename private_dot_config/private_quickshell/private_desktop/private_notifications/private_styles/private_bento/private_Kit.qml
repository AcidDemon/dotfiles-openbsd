pragma Singleton

import QtQuick
import qs.theme
import "../../Duration.js" as Duration

// the module grid, the colours derived from the theme's roles and the plates made of them
QtObject {
    readonly property real gap: 12
    readonly property color white: "white"

    readonly property color text: Theme.fg
    // bodies and statuses, then ages, app names and weekdays; overlay1 is too weak on the plates
    readonly property color text2: Theme.light ? mix(Base16.subtext0, 0.25, Base16.base05) : Base16.subtext0
    readonly property color text3: Theme.light ? mix(Base16.subtext0, 0.45, Base16.base05) : mix(Base16.subtext0, 0.62, Base16.overlay1)
    readonly property color accent: Theme.accClock
    readonly property color litInk: Theme.onAccent
    readonly property color tray: Qt.alpha(Base16.base00, 0.88)
    // a Rectangle's border has no fill under it, so the tray's colour is part of the rim's
    readonly property color rim: Theme.light ? white : Qt.alpha(mix(Base16.base05, 0.11, Base16.base00), 0.9)
    readonly property color shadow: Theme.light ? Qt.alpha(Base16.base05, 0.34) : Qt.alpha(Theme.crust, 0.6)
    readonly property color well: Theme.light ? mix(Theme.crust, 0.5, Base16.base02) : mix(Base16.base00, 0.36, Theme.crust)
    // the empty part of the fuse and of the progress line
    readonly property color off: Theme.light ? Base16.base04 : Base16.base03
    readonly property color tag: Theme.light ? Theme.stCritical : mix(Theme.stCritical, 0.8, Base16.base05)
    readonly property color tagInk: Theme.light ? white : Theme.crust

    readonly property color shade: Theme.light ? mix(Base16.base03, 0.92, Base16.base04) : Qt.darker(Theme.crust, 1.28)
    readonly property color edge: Theme.light ? mix(Base16.base04, 0.85, Base16.base05) : Qt.darker(Theme.crust, 1.82)
    readonly property color lip: Theme.light ? white : Base16.base04
    readonly property color slot: Theme.light ? mix(Base16.base02, 0.8, Base16.base03) : shade
    readonly property color foot: Theme.light ? Base16.base04 : Qt.darker(Theme.crust, 1.43)
    readonly property color cardHigh: Theme.light ? mix(Base16.base00, 0.35, white) : mix(Base16.base02, 0.72, Base16.base00)
    readonly property color cardLow: Theme.light ? mix(Base16.base00, 0.92, white) : mix(Base16.base02, 0.34, Base16.base00)

    // edge: top, middle, bottom. fill: top, bottom. shade: px until the fill has reached its bottom colour
    readonly property var plates: ({
        well: { edge: [edge, well, lip], fill: [shade, well], shade: 9 },
        slot: { edge: [edge, slot, lip], fill: [Theme.light ? mix(Base16.base04, 0.45, Base16.base03) : edge, slot], shade: 6 },
        card: { edge: [lip, mix(lip, 0.5, foot), foot], fill: [cardHigh, cardLow], shade: 0 },
        key: {
            edge: [lip, mix(lip, 0.5, foot), foot],
            fill: Theme.light ? [white, mix(Base16.base00, 0.7, white)] : [mix(Base16.base02, 0.78, Base16.base03), mix(Base16.base02, 0.88, Base16.base00)],
            shade: 0
        },
        lit: { edge: [mix(accent, 0.7, white), accent, Qt.darker(accent, 1.43)], fill: [mix(accent, 0.93, white), accent], shade: 0 },
        critical: Theme.light
            ? { edge: [mix(Theme.stCritical, 0.45, white), mix(Theme.stCritical, 0.57, white), mix(Theme.stCritical, 0.7, white)], fill: [mix(Theme.stCritical, 0.07, white), mix(Theme.stCritical, 0.11, white)], shade: 0 }
            : { edge: [mix(Theme.stCritical, 0.8, lip), mix(Theme.stCritical, 0.7, mix(lip, 0.5, foot)), mix(Theme.stCritical, 0.6, foot)], fill: [mix(Theme.stCritical, 0.24, cardHigh), mix(Theme.stCritical, 0.17, cardLow)], shade: 0 },
        selected: {
            edge: [accent, accent, accent],
            fill: Theme.light ? [white, mix(accent, 0.09, white)] : [mix(accent, 0.16, cardHigh), mix(accent, 0.11, cardLow)],
            shade: 0
        }
    })

    // opaque: `part` of a, the rest b
    function mix(a, part, b) {
        return Qt.tint(b, Qt.alpha(a, part));
    }

    // module of a screen this wide
    function moduleOf(screen) {
        return screen.width < 3000 ? 148 : 164;
    }

    // 2:31, not 02:31
    function clock(milliseconds) {
        return Duration.formatClock(milliseconds).replace(/^0(?=\d:)/, "");
    }
}
