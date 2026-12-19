import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.bar
import qs.theme

// the quick controls where the launcher keeps its shelf; the per-app mixer rises out of the volume key
Glass {
    id: dock

    required property var controls
    property bool active: false
    // volume and brightness above each other instead of side by side
    property bool stacked: false
    // as wide as the header: the sliders take what the names leave
    property real span: 1680 * k
    readonly property int levelColumns: stacked ? 1 : Math.max(1, sliders.names.length)
    readonly property real levelFixed: 22 * k + 104 * k * levelColumns + sliders.columnSpacing * (levelColumns - 1) + (canMix ? 72 : 22) * k
    readonly property real levelMin: levelFixed + 130 * k * levelColumns
    readonly property real otherKeys: switches.implicitWidth + 68 * k + 2 * row.spacing + 36 * k
    readonly property real k: look.k
    readonly property var items: [
        ...controls.ids,
        ...(controls.hasVolume ? ["volume"] : []),
        ...(controls.hasBrightness ? ["brightness"] : []),
        "mic"
    ]
    property int cursor: 0
    readonly property string current: active ? items[Math.min(cursor, items.length - 1)] : ""
    property bool mixerOpen: false
    readonly property bool canMix: controls.streams.length > 0

    function level(id, value) {
        if (id === "volume") controls.setVolume(value);
        else controls.setBrightness(value);
    }

    function levelOf(id) {
        return id === "volume" ? controls.volume : controls.brightness;
    }

    function key(event) {
        const isLevel = current === "volume" || current === "brightness";
        const delta = { [Qt.Key_Up]: 0.05, [Qt.Key_Down]: -0.05 }[event.key];
        if (event.key === Qt.Key_Left) cursor = (Math.min(cursor, items.length - 1) + items.length - 1) % items.length;
        else if (event.key === Qt.Key_Right) cursor = (cursor + 1) % items.length;
        else if (delta && isLevel) level(current, Math.max(0, Math.min(1, levelOf(current) + delta)));
        else if ([Qt.Key_Space, Qt.Key_Return, Qt.Key_Enter].includes(event.key)) {
            if (current === "volume" && event.key !== Qt.Key_Space && canMix) mixerOpen = !mixerOpen;
            else if (current === "volume") controls.toggleMute();
            else if (!isLevel && controls.available(current)) controls.toggle(current);
        } else return false;
        return true;
    }

    width: Math.max(span, otherKeys + levelMin)
    height: 100 * k
    radius: 30 * k
    shadow: 1
    onCanMixChanged: if (!canMix) mixerOpen = false

    Row {
        id: row

        x: 18 * dock.k
        y: 16 * dock.k
        height: 68 * dock.k
        spacing: 14 * dock.k

        Row {
            id: switches

            spacing: row.spacing

            Repeater {
                model: dock.controls.ids

                delegate: Row {
                    id: slot

                    required property string modelData
                    required property int index

                    spacing: row.spacing

                    Switch {
                        owner: dock
                        name: slot.modelData
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: slot.index === 2 || slot.index === dock.controls.ids.length - 1
                        width: 1
                        height: 44 * dock.k
                        color: Qt.alpha(Theme.fg, 0.18)
                    }
                }
            }
        }

        Rectangle {
            id: levels

            visible: dock.controls.hasVolume || dock.controls.hasBrightness
            width: dock.width - dock.otherKeys
            height: parent.height
            radius: 18 * dock.k
            color: Qt.alpha(Theme.fg, 0.07)

            Ring {
                inner: levels.radius
                shown: dock.current === "volume" || dock.current === "brightness"
            }

            Grid {
                id: sliders

                readonly property var names: dock.items.filter(id => id === "volume" || id === "brightness")

                x: 22 * dock.k
                anchors.verticalCenter: parent.verticalCenter
                columns: dock.stacked ? 1 : 2
                columnSpacing: 34 * dock.k

                Repeater {
                    model: sliders.names

                    delegate: Row {
                        id: slider

                        required property string modelData
                        readonly property bool volume: modelData === "volume"
                        readonly property bool muted: volume && dock.controls.muted
                        readonly property bool slim: dock.stacked && sliders.names.length > 1
                        readonly property bool current: dock.current === modelData

                        height: (slim ? 31 : 68) * dock.k
                        spacing: 14 * dock.k

                        Glyph {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 26 * dock.k
                            horizontalAlignment: Text.AlignHCenter
                            text: slider.volume ? (slider.muted ? "󰝟" : "󰕾") : "󰃟"
                            size: (slider.slim ? 21 : 24) * dock.k
                            color: slider.current ? Theme.accClock : mute.containsMouse ? Theme.fg : dock.look.soft

                            MouseArea {
                                id: mute

                                anchors {
                                    fill: parent
                                    margins: -6 * dock.k
                                }
                                enabled: slider.volume
                                hoverEnabled: true
                                onClicked: dock.controls.toggleMute()
                            }
                        }

                        Track {
                            anchors.verticalCenter: parent.verticalCenter
                            width: (levels.width - dock.levelFixed) / dock.levelColumns
                            height: 10 * dock.k
                            interactive: true
                            dim: slider.muted
                            value: dock.levelOf(slider.modelData)
                            onMoved: value => dock.level(slider.modelData, value)
                        }

                        Txt {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 50 * dock.k
                            text: slider.muted ? "Mute" : `${Math.round(dock.levelOf(slider.modelData) * 100)}%`
                            font.pixelSize: dock.look.px(slider.slim ? 16 : 18)
                            font.weight: slider.current ? Font.Bold : Font.DemiBold
                        }
                    }
                }
            }

            Rectangle {
                id: more

                anchors.right: parent.right
                visible: dock.canMix
                width: 58 * dock.k
                height: parent.height
                topRightRadius: 18 * dock.k
                bottomRightRadius: 18 * dock.k
                color: Qt.alpha(Theme.fg, moreMouse.containsMouse ? 0.12 : 0)

                Rectangle {
                    width: 1
                    height: parent.height
                    color: Qt.alpha(Theme.fg, 0.14)
                }

                Glyph {
                    anchors.centerIn: parent
                    text: dock.mixerOpen ? "\u{F0140}" : "\u{F0143}"
                    size: 24 * dock.k
                    color: dock.mixerOpen ? Theme.accClock : Theme.fg
                }

                MouseArea {
                    id: moreMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: dock.mixerOpen = !dock.mixerOpen
                }
            }
        }

        Switch {
            owner: dock
            name: "mic"
        }
    }

    Glass {
        id: mixer

        property real rise: dock.mixerOpen ? 1 : 0

        look: dock.look
        color: Theme.light ? Qt.alpha(Base16.base00, 0.96) : Qt.alpha(Base16.mantle, 0.96)
        blurred: rise > 0.5
        shadow: 1
        visible: rise > 0
        opacity: rise
        x: Math.min(dock.width - width, row.x + levels.x + levels.width / 2 - width / 2)
        y: -height - 14 * dock.k + (1 - rise) * 16 * dock.k
        width: 520 * dock.k
        height: streams.implicitHeight + 36 * dock.k
        radius: 26 * dock.k
        onRiseChanged: look.settle()

        Behavior on rise {
            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
        }

        Column {
            id: streams

            x: 22 * dock.k
            y: 18 * dock.k
            width: parent.width - 2 * x
            spacing: 4 * dock.k

            Txt {
                text: "Playing apps"
                bottomPadding: 8 * dock.k
                font.pixelSize: dock.look.px(20)
                font.weight: Font.DemiBold
            }

            Repeater {
                model: dock.controls.streams

                delegate: Row {
                    id: stream

                    required property var modelData
                    readonly property string name: dock.controls.streamName(modelData)

                    height: 50 * dock.k
                    spacing: 14 * dock.k

                    IconImage {
                        anchors.verticalCenter: parent.verticalCenter
                        implicitSize: 30 * dock.k
                        source: Quickshell.iconPath(DesktopEntries.heuristicLookup(stream.name)?.icon ?? "", true) || Quickshell.iconPath("application-x-executable", true)
                    }

                    Txt {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 130 * dock.k
                        text: stream.name
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.pixelSize: dock.look.px(17)
                        font.weight: Font.Normal
                    }

                    Glyph {
                        anchors.verticalCenter: parent.verticalCenter
                        text: stream.modelData.audio.muted ? "󰝟" : "󰕾"
                        size: 20 * dock.k
                        color: silence.containsMouse ? Theme.fg : dock.look.soft

                        MouseArea {
                            id: silence

                            anchors {
                                fill: parent
                                margins: -8 * dock.k
                            }
                            hoverEnabled: true
                            onClicked: stream.modelData.audio.muted = !stream.modelData.audio.muted
                        }
                    }

                    Track {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 186 * dock.k
                        height: 10 * dock.k
                        interactive: true
                        dim: stream.modelData.audio.muted
                        value: stream.modelData.audio.volume
                        onMoved: value => stream.modelData.audio.volume = value
                    }

                    Txt {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 52 * dock.k
                        horizontalAlignment: Text.AlignRight
                        text: `${Math.round(stream.modelData.audio.volume * 100)}%`
                        font.pixelSize: dock.look.px(16)
                    }
                }
            }

            Item {
                width: 1
                height: 8 * dock.k
            }

            Key {
                look: dock.look
                glyph: "\u{F062E}"
                label: "Open mixer"
                onClicked: dock.controls.openMixer()
            }
        }
    }

    // a connection shows the name it is on, everything else its own
    component Switch: Rectangle {
        id: key

        property var owner
        property string name: ""
        readonly property real k: owner.k
        readonly property bool on: owner.controls.on(name)
        readonly property string status: owner.controls.status(name)
        readonly property bool link: ["wifi", "bluetooth", "vpn"].includes(name)
        readonly property bool bare: name === "mic"
        readonly property bool named: link && on && status !== "On"

        width: bare ? height : line.implicitWidth + 40 * k
        height: 68 * k
        radius: 18 * k
        enabled: owner.controls.available(name)
        opacity: enabled ? 1 : 0.45
        color: on && !bare ? Theme.accClock : Qt.alpha(Theme.fg, mouse.containsMouse ? 0.15 : 0.07)
        scale: mouse.pressed ? 0.96 : 1

        Ring {
            inner: key.radius
            shown: key.owner.current === key.name
        }

        // on an accent key the ring above needs an edge of its own
        Rectangle {
            anchors.fill: parent
            visible: key.on && !key.bare && key.owner.current === key.name
            radius: key.radius
            color: "transparent"
            border.width: 2
            border.color: Theme.onAccent
        }

        Row {
            id: line

            anchors.centerIn: parent
            spacing: 11 * key.k

            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                text: key.owner.controls.glyph(key.name)
                size: 24 * key.k
                color: key.on && !key.bare ? Theme.onAccent : key.bare && !key.on ? Theme.stCritical : key.owner.look.soft
            }

            Txt {
                anchors.verticalCenter: parent.verticalCenter
                visible: !key.bare
                width: key.named ? Math.min(implicitWidth, (key.owner.stacked ? 140 : 190) * key.k) : implicitWidth
                elide: Text.ElideRight
                text: key.named ? key.status : key.owner.controls.title(key.name)
                textFormat: Text.PlainText
                font.pixelSize: key.owner.look.px(18)
                font.weight: key.on ? Font.Bold : Font.Medium
                color: key.on ? Theme.onAccent : Theme.fg
            }

            Txt {
                anchors.verticalCenter: parent.verticalCenter
                visible: key.link && !key.on
                text: key.status.split(" · ")[0].toLowerCase()
                textFormat: Text.PlainText
                font.pixelSize: key.owner.look.px(15)
                font.weight: Font.Normal
                color: key.owner.look.soft
            }
        }

        MouseArea {
            id: mouse

            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: event => event.button === Qt.RightButton ? key.owner.controls.configure(key.name) : key.owner.controls.toggle(key.name)
        }
    }
}
