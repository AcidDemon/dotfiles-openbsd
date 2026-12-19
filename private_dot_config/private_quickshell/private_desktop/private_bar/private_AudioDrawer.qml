import QtQuick
import Quickshell
import qs.theme
import "Parse.js" as Parse

Pill {
    id: root

    // the style's cards, see charts/Cards
    required property var cards
    readonly property var sink: Sys.sink
    readonly property var source: Sys.source
    readonly property int volume: Math.round((sink?.audio?.volume ?? 0) * 100)
    readonly property int micVolume: Math.round((source?.audio?.volume ?? 0) * 100)
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property bool micMuted: source?.audio?.muted ?? false
    readonly property string formFactor: {
        const props = sink?.properties ?? {};
        return props["device.form-factor"] ?? props["device.icon-name"] ?? "";
    }
    readonly property var backlight: Sys.backlight

    animated: false

    Drawer {
        // also while the levels card is up, or the drawer would close under it
        open: root.hovered || root.cards.host.wanted && root.cards.host.panel === root.cards.levels

        Cell {
            readonly property bool holdsCard: true

            visible: root.backlight !== null
            panel: root.cards.levels
            onScrolled: steps => Sys.stepBacklight(steps)

            Glyph {
                text: Parse.iconFor(root.backlight?.percent ?? 0, ["󰃞", "󰃟", "󰃠"])
                color: Theme.accBacklight
            }
            NumberText { value: root.backlight?.percent ?? 0 }
        }

        Sep { visible: root.backlight !== null }

        Cell {
            readonly property bool holdsCard: true

            panel: root.cards.levels
            onClicked: if (root.source) root.source.audio.muted = !root.micMuted

            Glyph {
                text: !root.source ? "󰍮" : root.micMuted ? "󰍭" : "󰍬"
                color: !root.source || root.micMuted ? Theme.stCritical : Theme.accMic
            }
            Txt {
                visible: root.source !== null
                text: root.micMuted ? "off" : `${root.micVolume}%`
                color: root.micMuted ? Theme.stCritical : Theme.fg
            }
        }
    }

    Cell {
        readonly property bool holdsCard: true

        panel: root.cards.levels
        onClicked: button => {
            if (button === Qt.MiddleButton) Quickshell.execDetached([Tools.pavucontrol]);
            else if (button === Qt.LeftButton && root.sink) root.sink.audio.muted = !root.muted;
        }
        onScrolled: steps => {
            if (root.sink) root.sink.audio.volume = Math.max(0, Math.min(1, root.sink.audio.volume + steps * 0.05));
        }

        Glyph {
            text: root.muted ? "󰝟"
                : /headset/.test(root.formFactor) ? "󰋎"
                : /headphone/.test(root.formFactor) ? "󰋋"
                : Parse.iconFor(root.volume, ["󰕿", "󰖀", "󰕾"])
            color: root.muted ? Theme.stCritical : Theme.accVolume
        }
        NumberText { value: root.volume }
    }
}
