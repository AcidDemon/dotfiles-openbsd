import QtQuick
import qs.theme
import "Parse.js" as Parse

Pill {
    id: root

    // the style's cards, see charts/Cards
    required property var cards
    // narrow screens: the tunnel name shows in the card only
    property bool compact: false

    Cell {
        readonly property bool holdsCard: true

        panel: root.cards.net

        Glyph {
            text: !Sys.netDevice ? "󰤭" : Sys.wifi ? Parse.iconFor(Sys.wifiStrength, ["󰤟", "󰤢", "󰤥", "󰤨"]) : "󰈀"
            color: Sys.netDevice ? Theme.accWifi : Theme.overlay0
        }
        NumberText {
            visible: Sys.wifi !== null
            value: Sys.wifiStrength
        }
    }

    Sep {}

    Cell {
        readonly property bool holdsCard: true

        panel: root.cards.vpn

        Glyph {
            text: "󰖂"
            color: Vpn.kind === "wireguard" ? Theme.vpnWireguard
                : Vpn.kind === "tailscale" ? Theme.vpnTailscale
                : Theme.stInactive
        }
        Txt {
            visible: text !== "" && !root.compact
            fade: true
            text: Vpn.label
        }
    }
}
