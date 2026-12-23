import QtQuick
import QtQuick.Layouts
import qs.bar
import qs.notifications
import qs.theme
import "../../theme/Outline.js" as Outline

// The launcher drawer's glass turned against the right screen edge.
Item {
    id: root

    required property var host
    readonly property var controls: host.controls
    // openbsd: 500 on ted; narrower for nemo's 1920 px
    readonly property real panelWidth: 440
    // how far the ends curve along the screen edge, and how far into the panel the curve reaches
    readonly property real flare: 44
    readonly property real flareDepth: 110
    readonly property real radius: 30
    readonly property bool shown: opened && !host.closing
    readonly property real keySize: 30
    // room beside the sliders for the microphone and per-app keys
    readonly property real sideWidth: 2 * (keySize + 8)
    property bool opened: false
    property real slide: shown ? 0 : panelWidth + 30
    property bool perAppOpen: false

    Component.onCompleted: opened = true

    Behavior on slide {
        // no overshoot: the flared ends must never lift off the screen edge
        NumberAnimation {
            duration: root.shown ? 380 : 260
            easing.type: root.shown ? Easing.OutQuint : Easing.InCubic
        }
    }

    Item {
        id: sliding

        anchors.fill: parent

        transform: Translate {
            x: root.slide
        }

        Item {
            id: panel

            // the launcher's outline turned to lie against the right edge
            readonly property var geometry: ({
                width: height - 2 * root.flare,
                height: root.panelWidth,
                flare: root.flare,
                flareHeight: root.flareDepth
            })

            anchors {
                top: parent.top
                bottom: parent.bottom
                right: parent.right
                // the upper curve ends clear of the bar
                topMargin: Theme.railMarginTop + Theme.railHeight + 8
                bottomMargin: 10
            }
            width: root.panelWidth

            GlassEdge {
                id: glass

                anchors.fill: parent
                outline: Outline.side(panel.geometry, 0, 0, root.radius)
                glowInner: Outline.side(panel.geometry, 8, 8, root.radius - 8)
                rimInner: Outline.side(panel.geometry, 1.6, 1.6, root.radius - 1.6)
                shadowX: -6
            }

            MouseArea {
                anchors.fill: parent
                containmentMask: glass.body
                onClicked: root.host.focusKeys()
            }

            ColumnLayout {
                anchors {
                    fill: parent
                    leftMargin: 12
                    topMargin: root.flare + 14
                    bottomMargin: root.flare + 12
                    rightMargin: 12
                }
                spacing: 10

                Grid {
                    id: tiles

                    // fixed: a width derived from the Grid's own size spins forever
                    readonly property real tileWidth: (root.panelWidth - 24 - columnSpacing) / 2

                    columns: 2
                    columnSpacing: 10
                    rowSpacing: 8

                    Repeater {
                        model: root.controls.ids

                        delegate: QuickTile {
                            required property string modelData

                            width: tiles.tileWidth
                            // openbsd: 64 on ted; nemo's 1080 px left room for one notification
                            implicitHeight: 52
                            enabled: root.controls.available(modelData)
                            glyph: root.controls.glyph(modelData)
                            title: root.controls.title(modelData)
                            status: root.controls.status(modelData)
                            on: root.controls.on(modelData)
                            accent: modelData === "dnd" ? (Base16.muted ? Theme.accClock : Base16.base0E)
                                : modelData === "night" ? Base16.base07
                                : Theme.accClock
                            onClicked: root.controls.toggle(modelData)
                            onRightClicked: root.controls.configure(modelData)
                        }
                    }
                }

                PlasticSlider {
                    Layout.fillWidth: true
                    Layout.rightMargin: root.sideWidth
                    visible: root.controls.hasBrightness
                    glyph: "󰃟"
                    accent: Base16.base07
                    value: root.controls.brightness
                    onMoved: value => root.controls.setBrightness(value)
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    PlasticSlider {
                        Layout.fillWidth: true
                        glyph: root.controls.muted ? "󰝟" : "󰕾"
                        accent: root.controls.muted ? Theme.overlay0 : Base16.base0D
                        value: root.controls.volume
                        onMoved: value => root.controls.setVolume(value)
                        onGlyphClicked: root.controls.toggleMute()
                    }

                    Keycap {
                        Layout.preferredWidth: root.keySize
                        Layout.preferredHeight: root.keySize
                        enabled: root.controls.available("mic")
                        radius: 8
                        depth: 3
                        glyph: root.controls.glyph("mic")
                        glyphSize: 16
                        active: root.controls.on("mic")
                        onClicked: root.controls.toggle("mic")
                    }

                    Item {
                        Layout.preferredWidth: root.keySize
                        Layout.preferredHeight: root.keySize

                        Keycap {
                            anchors.fill: parent
                            visible: root.controls.streams.length > 0
                            radius: 8
                            depth: 3
                            glyph: root.perAppOpen ? "\u{F0143}" : "\u{F0140}"
                            glyphSize: 14
                            active: root.perAppOpen
                            onClicked: root.perAppOpen = !root.perAppOpen
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.rightMargin: root.sideWidth
                    visible: root.perAppOpen && root.controls.streams.length > 0
                    spacing: 6

                    Repeater {
                        model: root.controls.streams

                        delegate: PlasticSlider {
                            required property var modelData

                            Layout.fillWidth: true
                            implicitHeight: 30
                            glyph: modelData.audio.muted ? "󰝟" : "󰕾"
                            label: root.controls.streamName(modelData)
                            accent: modelData.audio.muted ? Theme.overlay0 : Theme.sapphire
                            value: modelData.audio.volume
                            onMoved: value => modelData.audio.volume = value
                            onGlyphClicked: modelData.audio.muted = !modelData.audio.muted
                        }
                    }

                    Keycap {
                        Layout.alignment: Qt.AlignRight
                        implicitHeight: 28
                        radius: 8
                        depth: 3
                        label: "Open mixer"
                        labelSize: 12
                        onClicked: root.controls.openMixer()
                    }
                }

                MediaCard {
                    Layout.fillWidth: true
                    visible: root.controls.player !== null
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    spacing: 8

                    Txt {
                        Layout.fillWidth: true
                        // typing turns the heading into the filter
                        text: root.host.query === "" ? "Notifications" : `\u{F0349} ${root.host.query}▏`
                        textFormat: Text.PlainText
                        elide: Text.ElideLeft
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                    }

                    Keycap {
                        implicitHeight: 32
                        radius: 9
                        depth: 3
                        enabled: root.host.entries.length > 0
                        label: root.host.query === "" ? "Clear All" : "Clear Found"
                        onClicked: root.host.clear()
                    }
                }

                Plastic {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 100
                    color: Theme.crust
                    radius: 14
                    recessed: true
                    depth: 0

                    Flickable {
                        id: flick

                        readonly property bool overflows: contentHeight > height + 1

                        function reveal(item) {
                            const bottom = item.y + item.height - height;
                            contentY = Math.max(0, Math.min(item.y, Math.max(contentY, bottom)));
                        }

                        anchors {
                            fill: parent
                            margins: 8
                        }
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        contentWidth: width
                        contentHeight: list.implicitHeight

                        ColumnLayout {
                            id: list

                            width: parent.width
                            spacing: 10

                            Repeater {
                                model: KeyedModel {
                                    items: root.host.entries
                                }

                                delegate: NotificationSlot {
                                    required property var modelData

                                    Layout.fillWidth: true
                                    notification: modelData.newest
                                    older: modelData.items.slice(1)
                                    timeoutMs: 0
                                    selected: root.host.currentEntry?.key === modelData.key
                                    onSelectedChanged: if (selected) flick.reveal(this)
                                    onActivated: action => Notifs.activate(modelData.newest, action)
                                }
                            }
                        }
                    }

                    // more below: the list fades out at the bottom edge
                    Rectangle {
                        anchors {
                            left: parent.left
                            right: parent.right
                            bottom: parent.bottom
                            margins: 2
                        }
                        height: 48
                        radius: 12
                        opacity: flick.overflows && !flick.atYEnd ? 1 : 0
                        gradient: Gradient {
                            GradientStop { position: 0; color: Qt.alpha(Theme.crust, 0) }
                            GradientStop { position: 1; color: Theme.crust }
                        }

                        Behavior on opacity {
                            NumberAnimation { duration: Theme.animFast }
                        }
                    }

                    Rectangle {
                        x: parent.width - 6
                        y: 8 + (flick.height - height) * (flick.contentY / Math.max(1, flick.contentHeight - flick.height))
                        visible: flick.overflows
                        width: 3
                        height: Math.max(24, flick.height * flick.height / Math.max(1, flick.contentHeight))
                        radius: 1.5
                        color: Theme.fg
                        opacity: flick.moving || listHover.hovered ? 0.45 : 0.15

                        Behavior on opacity {
                            NumberAnimation { duration: Theme.animNormal }
                        }
                    }

                    HoverHandler {
                        id: listHover
                    }

                    Txt {
                        anchors.centerIn: parent
                        visible: root.host.entries.length === 0
                        text: root.host.query === "" ? "No notifications" : "Nothing matches"
                        color: Theme.fgDim
                    }
                }

                ToolDock {
                    Layout.fillWidth: true
                    Layout.topMargin: 2
                    onReleaseFocus: root.host.focusKeys()
                }
            }
        }
    }
}
