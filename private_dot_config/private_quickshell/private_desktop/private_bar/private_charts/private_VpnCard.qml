import QtQuick
import QtQuick.Shapes
import qs.bar
import qs.theme
import "HistoryMath.js" as M

// Every tunnel that is up, a block each: a WireGuard link with its traffic, Tailscale with its peers, read while
// the card is open. With nothing up it says so.
Column {
    id: card

    // the family's tones, see Cards
    required property var look
    readonly property real inner: 600
    // Parse.tailscale
    readonly property var ts: Vpn.status
    readonly property bool tailscale: Vpn.tailscale !== null || (ts?.state ?? "Running") !== "Running"
    readonly property var active: ts?.active.slice(0, 8) ?? []
    readonly property color upColor: Qt.alpha(look.strong, Theme.light ? 0.55 : 0.5)

    // NetworkManager's name for a WireGuard link
    function connection(dev) {
        return Net.devices[dev]?.connection || dev;
    }

    function rate(v) {
        return `${M.bytes(v)}/s`;
    }

    component Mono: Text {
        color: card.look.dim
        font.family: card.look.mono
        font.pixelSize: 14
        font.hintingPreference: Font.PreferFullHinting
        renderType: Text.NativeRendering
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    component Name: Text {
        color: card.look.strong
        font.family: card.look.display
        font.variableAxes: ({ wdth: card.look.stretch })
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    component Rule: Rectangle {
        width: card.inner
        height: 1
        color: Qt.alpha(card.look.line, 0.55)
    }

    // a block's first line: the tunnel's colour, its name and kind, and aside on the right
    component Title: Item {
        id: title

        property color tint
        property string name
        property string kind
        property string aside
        property color asideColor: card.look.strong

        width: card.inner
        height: 26

        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            text: "󰖂"
            size: 17
            color: title.tint
            renderType: Text.QtRendering
        }

        Name {
            id: titleName

            x: 28
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 220)
            text: title.name
            font.pixelSize: 18
            font.weight: 640
        }

        Mono {
            x: titleName.x + titleName.width + 10
            anchors.verticalCenter: parent.verticalCenter
            width: asideText.x - x - 12
            text: title.kind
            color: card.look.soft
        }

        Mono {
            id: asideText

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: title.aside
            color: title.asideColor
        }
    }

    // label, then up to three values in columns
    component Line: Row {
        id: line

        property string label
        property var values: []
        property var widths: [150, 150]
        property color valueColor: card.look.strong

        Mono {
            width: 84
            text: line.label
        }

        Repeater {
            model: line.values

            delegate: Mono {
                required property string modelData
                required property int index

                width: line.widths[index] ?? card.inner - 84 - line.widths.reduce((a, b) => a + b, 0)
                text: modelData
                color: line.valueColor
            }
        }
    }

    // the last five minutes: down over the middle line, up under it, on one scale
    component Spark: Shape {
        id: spark

        property var series: null
        property color tint
        readonly property var down: series ? History.tail(series, "down", 300000) : null
        readonly property var up: series ? History.tail(series, "up", 300000) : null
        readonly property real peak: Math.max(1000, down?.max ?? 0, up?.max ?? 0)

        function area(values, sign) {
            const mid = height / 2;
            const x = i => width - (values.length - 1 - i) * width / 100;
            const points = values.map((v, i) => Qt.point(x(i), mid - sign * (mid - 1) * v / peak));
            return values.length < 2 ? [] : [Qt.point(x(0), mid)].concat(points, [Qt.point(width, mid)]);
        }

        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: Qt.alpha(card.look.line, 0.55)
            strokeWidth: 1
            fillColor: "transparent"
            startX: 0
            startY: spark.height / 2

            PathLine {
                x: spark.width
                y: spark.height / 2
            }
        }

        ShapePath {
            strokeColor: spark.tint
            strokeWidth: 1.5
            fillColor: Qt.alpha(spark.tint, 0.18)

            PathPolyline {
                path: spark.area(spark.down?.values ?? [], 1)
            }
        }

        ShapePath {
            strokeColor: card.upColor
            strokeWidth: 1.5
            fillColor: Qt.alpha(card.upColor, 0.18)

            PathPolyline {
                path: spark.area(spark.up?.values ?? [], -1)
            }
        }
    }

    component Warning: Row {
        property alias text: warningText.text

        spacing: 8

        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            text: "󰀦"
            size: 15
            color: Theme.stWarning
            renderType: Text.QtRendering
        }

        Mono {
            id: warningText

            width: card.inner - 23
            color: Theme.stWarning
        }
    }

    leftPadding: 24
    rightPadding: 24
    topPadding: 20
    bottomPadding: 22
    spacing: 12

    // Tailscale's peers and health change while the card is open
    Timer {
        interval: 10000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            Vpn.refresh();
            Vpn.askTailscale();
            Net.refresh();
        }
    }

    Item {
        width: card.inner
        height: 46

        Rectangle {
            y: 3
            width: 40
            height: 40
            radius: 20
            color: card.look.seat
            border.width: 2
            border.color: Vpn.kind === "wireguard" ? Theme.vpnWireguard : Vpn.kind === "tailscale" ? Theme.vpnTailscale : Qt.alpha(card.look.line, 0.75)

            Glyph {
                anchors.centerIn: parent
                text: Vpn.kind === "down" ? "󰦞" : "󰖂"
                size: 18
                color: parent.border.color
                renderType: Text.QtRendering
            }
        }

        Name {
            x: 54
            y: 1
            text: "VPN"
            font.pixelSize: 20
            font.weight: 640
        }

        Mono {
            x: 54
            y: 27
            width: card.inner - x
            text: Vpn.links.length ? Vpn.links.map(l => l.kind === "tailscale" ? "Tailscale" : card.connection(l.dev)).join(" · ") + " up" : "no tunnel up"
            color: card.look.soft
        }
    }

    Repeater {
        model: Vpn.wireguard

        delegate: Column {
            id: wg

            required property var modelData
            readonly property var rate: Net.rates[modelData.dev] ?? { down: 0, up: 0 }
            readonly property var moved: Net.counters[modelData.dev] ?? { rx: 0, tx: 0 }

            spacing: 8

            Rule {}

            Title {
                tint: Theme.vpnWireguard
                name: card.connection(wg.modelData.dev)
                kind: "WireGuard"
                aside: wg.modelData.v4.join(", ")
            }

            Item {
                width: card.inner
                height: 46

                Column {
                    y: 2
                    spacing: 6

                    Line {
                        label: "now"
                        values: [`↓ ${card.rate(wg.rate.down)}`, `↑ ${card.rate(wg.rate.up)}`]
                    }

                    // the counters start when the link does
                    Line {
                        label: "since up"
                        values: [`↓ ${M.bytes(wg.moved.rx)}`, `↑ ${M.bytes(wg.moved.tx)}`]
                    }
                }

                Spark {
                    anchors.right: parent.right
                    width: 200
                    height: 46
                    tint: Theme.vpnWireguard
                    series: {
                        History.revision;
                        return History.tunnels[wg.modelData.dev] ?? null;
                    }
                }
            }
        }
    }

    Column {
        visible: card.tailscale
        spacing: 8

        Rule {}

        Title {
            tint: Theme.vpnTailscale
            name: "Tailscale"
            kind: card.ts ? [card.ts.name, card.ts.ip].filter(Boolean).join(" · ") : Vpn.tailscale?.v4[0] ?? ""
            aside: card.ts?.state && card.ts.state !== "Running" ? card.ts.state : card.ts?.tailnet ?? ""
            asideColor: card.ts?.state && card.ts.state !== "Running" ? Theme.stWarning : card.look.soft
        }

        Row {
            visible: card.ts?.state === "Running"

            Line {
                label: "exit node"
                values: [card.ts?.exitNode || "none"]
                widths: [216]
            }

            Line {
                label: "peers"
                values: [`${card.ts?.online ?? 0} of ${card.ts?.total ?? 0} online`]
                widths: [216]
            }
        }

        Repeater {
            model: card.ts?.state === "Running" ? Math.max(1, card.active.length) : 0

            delegate: Line {
                required property int index
                readonly property var peer: card.active[index] ?? null

                label: index === 0 ? "active" : ""
                values: !peer ? ["none"] : [peer.name, peer.direct ? "direct" : peer.relay ? `via ${peer.relay}` : "relayed", `↓ ${M.bytes(peer.rx)}   ↑ ${M.bytes(peer.tx)}`]
                widths: [190, 130]
            }
        }

        Line {
            readonly property int rest: (card.ts?.total ?? 0) - card.active.length
            readonly property int restOnline: (card.ts?.online ?? 0) - card.active.length

            visible: card.ts?.state === "Running" && rest > 0
            values: [`${rest} more · ${Math.max(0, restOnline)} online`]
            widths: []
            valueColor: card.look.soft
        }

        Repeater {
            model: card.ts?.health ?? []

            delegate: Warning {
                required property string modelData

                text: modelData
            }
        }

        Warning {
            readonly property real expiry: card.ts?.expiry ?? Infinity
            readonly property int days: Math.round(expiry / 86400000)

            visible: expiry < 14 * 86400000
            text: expiry <= 0 ? "key expired" : expiry < 86400000 ? `key expires in ${M.span(expiry)}` : `key expires in ${days} day${days === 1 ? "" : "s"}`
        }
    }
}
