import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Widgets
import qs.bar
import qs.theme
import "../../notifications/styles/sidecar" as Sidecar

// Every output and input, and the apps that play or record: drag or scroll a volume, click a key to mute and a
// device's name to make it the default.
// ponytail: no scrolling, a row per node fits ted; a Flickable when a machine has more than the screen holds
Column {
    id: card

    // the family's tones, see Cards
    required property var look
    // PipeWire has no monitor nodes of its own; one named so is a monitor all the same
    readonly property var nodes: Pipewire.nodes.values.filter(n => n.audio && !n.name.endsWith(".monitor"))
    readonly property var outputs: nodes.filter(n => !n.isStream && n.isSink)
    readonly property var inputs: nodes.filter(n => !n.isStream && !n.isSink)
    readonly property var playing: nodes.filter(n => n.isStream && n.isSink)
    readonly property var recording: nodes.filter(n => n.isStream && !n.isSink)
    readonly property real inner: 600

    signal closed

    function label(node) {
        return (node?.description || node?.nickname || node?.name || "").replace(/\s+/g, " ");
    }

    function app(stream) {
        return stream.properties["application.name"] || label(stream);
    }

    // the device a stream plays to or records from, not an app that records it
    function peer(stream) {
        const group = Pipewire.linkGroups.values.find(g => g.source === stream && !g.target.isStream || g.target === stream && !g.source.isStream);
        return label(!group ? null : group.source === stream ? group.target : group.source);
    }

    component Mono: Text {
        color: card.look.dim
        font.family: card.look.mono
        font.pixelSize: 13
        font.hintingPreference: Font.PreferFullHinting
        renderType: Text.NativeRendering
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    component Name: Text {
        color: card.look.strong
        font.family: card.look.display
        font.variableAxes: ({ wdth: card.look.stretch })
        font.weight: 600
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    component Section: Item {
        property alias text: title.text

        width: card.inner
        height: 34

        Rectangle {
            width: parent.width
            height: 1
            color: Qt.alpha(card.look.line, 0.55)
        }

        Mono {
            id: title

            anchors.bottom: parent.bottom
            color: card.look.soft
            font.pixelSize: 14
        }
    }

    component Empty: Mono {
        width: card.inner
        height: 30
        leftPadding: 54
        verticalAlignment: Text.AlignVCenter
    }

    // a device or an app: the key mutes, the track sets the volume
    component Channel: Item {
        id: channel

        required property var modelData
        readonly property var node: modelData
        property string name: card.label(node)
        property var lines: []
        property string glyph
        property string mutedGlyph: "\u{F075F}"
        property string icon: ""
        property bool chosen: false
        // a device: a click on its name makes it the default
        property bool device: false
        readonly property bool muted: node.audio?.muted ?? false

        signal picked

        width: card.inner
        height: Math.max(50, label.implicitHeight + 10)

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 40
            height: 40
            radius: Math.min(12, card.look.radius)
            color: channel.muted ? Theme.stCritical : keyArea.containsMouse ? Qt.tint(card.look.raised, Qt.alpha(card.look.strong, 0.1)) : card.look.raised

            IconImage {
                anchors.centerIn: parent
                visible: channel.icon !== "" && !channel.muted
                implicitSize: 24
                source: channel.icon
            }

            Glyph {
                anchors.centerIn: parent
                visible: channel.icon === "" || channel.muted
                text: channel.muted ? channel.mutedGlyph : channel.glyph
                size: 19
                color: channel.muted ? Theme.onAccent : channel.chosen ? card.look.accent : card.look.soft
                renderType: Text.QtRendering
            }

            MouseArea {
                id: keyArea

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: channel.node.audio.muted = !channel.muted
            }
        }

        Column {
            id: label

            x: 54
            anchors.verticalCenter: parent.verticalCenter
            width: 230
            spacing: 1

            Name {
                width: parent.width
                text: channel.name
                color: channel.chosen || nameArea.containsMouse ? card.look.strong : Base16.base05
                font.pixelSize: 16
            }

            Repeater {
                model: nameArea.containsMouse && channel.device && !channel.chosen ? ["make default"] : channel.lines.filter(Boolean)

                delegate: Mono {
                    required property string modelData

                    width: label.width
                    text: modelData
                    color: channel.chosen ? card.look.accent : card.look.dim
                }
            }
        }

        MouseArea {
            id: nameArea

            x: label.x
            width: label.width
            height: parent.height
            enabled: channel.device
            hoverEnabled: true
            cursorShape: channel.chosen ? Qt.ArrowCursor : Qt.PointingHandCursor
            onClicked: channel.picked()
        }

        Sidecar.Track {
            id: track

            anchors {
                left: label.right
                leftMargin: 16
                right: percent.left
                rightMargin: 10
                verticalCenter: parent.verticalCenter
            }
            thickness: 8
            groove: card.look.raised
            accent: channel.muted ? Qt.alpha(card.look.dim, 0.55) : card.look.accent
            value: channel.node.audio?.volume ?? 0
            onMoved: v => channel.node.audio.volume = v
        }

        Mono {
            id: percent

            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            width: 52
            horizontalAlignment: Text.AlignRight
            // the track ends at 100 %, PipeWire goes further
            text: `${Math.round((track.value > 1 ? track.value : track.shown) * 100)} %`
            color: channel.muted ? card.look.dim : card.look.strong
            font.pixelSize: 15
            font.features: ({ tnum: 1 })
        }
    }

    leftPadding: 24
    rightPadding: 24
    topPadding: 16
    bottomPadding: 18
    spacing: 4

    PwObjectTracker {
        objects: card.nodes
    }

    Item {
        width: card.inner
        height: 40

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                text: "\u{F066A}"
                size: 20
                color: card.look.accent
                renderType: Text.QtRendering
            }

            Name {
                anchors.verticalCenter: parent.verticalCenter
                text: "Mixer"
                font.pixelSize: 21
                font.weight: 640
            }
        }

        Sidecar.IconKey {
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            size: 36
            radius: Math.min(size / 2, card.look.radius)
            glyph: "\u{F0156}"
            fill: card.look.raised
            ink: card.look.strong
            onClicked: card.closed()
        }
    }

    Section {
        text: "Outputs"
    }

    Repeater {
        model: card.outputs

        delegate: Channel {
            readonly property string form: node.properties["device.form-factor"] ?? node.properties["device.icon-name"] ?? ""

            glyph: /headset/.test(form) ? "\u{F02CE}" : /headphone/.test(form) ? "\u{F02CB}" : "\u{F04C3}"
            chosen: node === Pipewire.defaultAudioSink
            lines: [chosen ? "default" : ""]
            device: true
            onPicked: Pipewire.preferredDefaultAudioSink = node
        }
    }

    Empty {
        visible: card.outputs.length === 0
        text: "No output"
    }

    Section {
        text: "Inputs"
    }

    Repeater {
        model: card.inputs

        delegate: Channel {
            glyph: "\u{F036C}"
            mutedGlyph: "\u{F036D}"
            chosen: node === Pipewire.defaultAudioSource
            lines: [chosen ? "default" : ""]
            device: true
            onPicked: Pipewire.preferredDefaultAudioSource = node
        }
    }

    Empty {
        visible: card.inputs.length === 0
        text: "No input"
    }

    Repeater {
        model: card.recording

        delegate: Channel {
            name: card.app(node)
            icon: Quickshell.iconPath(node.properties["application.icon-name"] || DesktopEntries.heuristicLookup(name)?.icon || "", true)
            glyph: "\u{F036C}"
            mutedGlyph: "\u{F036D}"
            lines: [node.properties["media.name"] ?? "", card.peer(node) && `← ${card.peer(node)}`]
        }
    }

    Section {
        text: "Apps"
    }

    Repeater {
        model: card.playing

        delegate: Channel {
            name: card.app(node)
            icon: Quickshell.iconPath(node.properties["application.icon-name"] || DesktopEntries.heuristicLookup(name)?.icon || "", true)
            glyph: "\u{F075A}"
            lines: [node.properties["media.name"] ?? "", card.peer(node) && `→ ${card.peer(node)}`]
        }
    }

    Empty {
        visible: card.playing.length === 0
        text: "No app plays sound"
    }
}
