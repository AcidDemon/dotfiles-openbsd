import QtQuick
import qs.theme

Pill {
    id: root

    // the style's cards, see charts/Cards
    required property var cards
    readonly property var mem: Sys.mem
    readonly property var temp: Sys.temp
    readonly property color tempText: temp?.cls === "critical" ? Theme.stCritical
        : temp?.cls === "warning" ? Theme.stWarning
        : Theme.fg

    Cell {
        readonly property bool holdsCard: true

        panel: root.cards.cpu

        Glyph { text: "󰻠"; color: Theme.accCpu }
        NumberText { value: Sys.cpu; padTo: 2 }
    }

    Sep {}

    Cell {
        readonly property bool holdsCard: true

        panel: root.cards.ram

        Glyph { text: "󰍛"; color: Theme.accMemory }
        NumberText { value: root.mem.usedG; decimals: 1; suffix: "G" }
    }

    Sep { visible: root.temp !== null }

    Cell {
        readonly property bool holdsCard: true

        visible: root.temp !== null
        panel: root.cards.temp

        Glyph {
            text: "󰔏"
            color: root.temp?.cls === "good" ? Theme.accTemp : root.tempText
            pulsing: root.temp?.cls === "critical"
        }
        NumberText { value: root.temp?.value ?? 0; suffix: "°"; color: root.tempText }
    }
}
