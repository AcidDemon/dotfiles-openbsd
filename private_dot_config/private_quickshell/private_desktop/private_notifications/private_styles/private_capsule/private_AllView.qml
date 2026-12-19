import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.bar
import qs.theme
import "../../Duration.js" as Duration

// the column under the control capsule: toggles, sliders, media, one sheet per sender, tools
Item {
    id: root

    required property var panel
    readonly property var host: panel.host
    readonly property var controls: panel.controls
    readonly property var m: panel.m
    readonly property bool hasNotes: host.entries.length > 0
    readonly property var toggleNames: ({ dnd: "Silence", night: "Night light", mic: "Mic" })
    readonly property point origin: Qt.point(panel.columnX, panel.belowY)
    readonly property var openTodos: Todos.sorted.filter(item => !item.done)
    readonly property list<Region> glass: {
        const notes = [];
        for (let i = 0; i < sheets.count; i++) notes.push(...(sheets.itemAt(i)?.glass ?? []));
        return [toggles.region, brightness.region, volume.region, mixer.region, media.region, clearBack.region, empty.region, tools.region, ...notes];
    }
    // what the pieces around the list leave of the screen
    readonly property real listRoom: panel.room - toggles.height - clearRow.height - tools.height - 3 * m.gap
        - (sliders.visible ? sliders.height + m.gap : 0) - (media.visible ? media.height + m.gap : 0)

    implicitHeight: column.implicitHeight

    function status(id) {
        // the rest of the VPN's line is about Tailscale, which the bar shows
        return id === "screenshot" ? "Area" : controls.status(id).split(" · ")[0];
    }

    Column {
        id: column

        width: parent.width
        spacing: root.m.gap

        move: Transition {
            enabled: root.panel.settled
            NumberAnimation { property: "y"; duration: 260; easing.type: Easing.OutQuint }
        }

        GlassPiece {
            id: toggles

            width: parent.width
            height: root.m.chip + 80
            radius: root.m.sheet
            origin: root.origin
            transform: DropIn { piece: toggles; panel: root.panel; order: 1 }

            Row {
                x: 10
                y: 18

                Repeater {
                    model: root.controls.ids.filter(id => id !== "screenshot").concat("mic", "screenshot")

                    delegate: Item {
                        id: chip

                        required property string modelData

                        width: (root.m.column - 20) / 7
                        height: root.m.chip + 44

                        RoundKey {
                            anchors.horizontalCenter: parent.horizontalCenter
                            size: root.m.chip
                            enabled: root.controls.available(chip.modelData)
                            glyph: root.controls.glyph(chip.modelData)
                            on: root.controls.on(chip.modelData)
                            onClicked: root.controls.toggle(chip.modelData)
                            onRightClicked: root.controls.configure(chip.modelData)
                        }

                        Label {
                            y: root.m.chip + 8
                            width: parent.width
                            height: 19
                            horizontalAlignment: Text.AlignHCenter
                            text: root.toggleNames[chip.modelData] ?? root.controls.title(chip.modelData)
                            font.pixelSize: root.m.label
                            font.weight: Font.DemiBold
                        }

                        Mono {
                            x: 3
                            y: root.m.chip + 28
                            width: parent.width - 6
                            height: 16
                            horizontalAlignment: Text.AlignHCenter
                            text: root.status(chip.modelData)
                            elide: Text.ElideRight
                            font.pixelSize: 12
                            color: Base16.subtext0
                        }
                    }
                }
            }
        }

        Item {
            id: sliders

            readonly property bool mixing: root.panel.mixerOpen && root.controls.streams.length > 0
            readonly property real mixerHeight: streamList.height + 36 + 28
            readonly property real half: (width - root.m.gap) / 2
            property real shownMixer: mixing ? mixerHeight : 0

            width: parent.width
            height: root.m.slider + (mixing ? 8 + mixerHeight : 0)
            visible: root.controls.hasBrightness || root.controls.hasVolume
            transform: DropIn { piece: sliders; panel: root.panel; order: 2 }

            Behavior on shownMixer {
                id: mixerRoll

                NumberAnimation {
                    duration: mixerRoll.targetValue === 0 ? 140 : 260
                    easing.type: mixerRoll.targetValue === 0 ? Easing.InCubic : Easing.OutQuint
                }
            }

            GlassPiece {
                id: brightness

                width: root.controls.hasVolume ? sliders.half : sliders.width
                height: root.m.slider
                visible: root.controls.hasBrightness
                origin: Qt.point(root.origin.x, root.origin.y + sliders.y)

                PillSlider {
                    x: 8
                    y: 8
                    width: parent.width - 24
                    height: parent.height - 16
                    glyph: "\u{F00DF}"
                    tone: Base16.base07
                    value: root.controls.brightness
                    onMoved: value => root.controls.setBrightness(value)
                }
            }

            GlassPiece {
                id: volume

                x: root.controls.hasBrightness ? sliders.half + root.m.gap : 0
                width: sliders.width - x
                height: root.m.slider
                visible: root.controls.hasVolume
                origin: brightness.origin

                PillSlider {
                    x: 8
                    y: 8
                    width: parent.width - 16 - (expander.visible ? expander.width + 10 : 8)
                    height: parent.height - 16
                    glyph: root.controls.muted ? "\u{F075F}" : "\u{F057E}"
                    muted: root.controls.muted
                    value: root.controls.volume
                    onMoved: value => root.controls.setVolume(value)
                    onGlyphClicked: root.controls.toggleMute()
                }

                RoundKey {
                    id: expander

                    anchors {
                        right: parent.right
                        rightMargin: 8
                        verticalCenter: parent.verticalCenter
                    }
                    size: parent.height - 16
                    visible: root.controls.streams.length > 0
                    glyph: on ? "\u{F0143}" : "\u{F0140}"
                    glyphSize: 22
                    on: sliders.mixing
                    badge: on ? "" : root.controls.streams.length
                    onClicked: root.panel.mixerOpen = !root.panel.mixerOpen
                }
            }

            GlassPiece {
                id: mixer

                x: root.m.inset
                y: root.m.slider + 8
                width: parent.width - 2 * root.m.inset
                height: sliders.shownMixer
                visible: height > 1
                radius: 26
                clipped: true
                origin: brightness.origin

                Flickable {
                    id: streamList

                    x: 14
                    y: 10
                    width: root.m.column - 2 * root.m.inset - 28
                    // five rows, the rest scrolls
                    height: Math.min(streams.implicitHeight, 5 * 52 - 8)
                    contentHeight: streams.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: streams

                        width: streamList.width
                        spacing: 8

                        Repeater {
                            model: root.controls.streams

                            delegate: Item {
                                id: stream

                                required property var modelData
                                readonly property string name: root.controls.streamName(modelData) ?? ""
                                readonly property string icon: Notifs.iconOf({ appName: name, appIcon: modelData.properties?.["application.icon-name"] })
                                readonly property bool muted: modelData.audio?.muted ?? false

                                width: streams.width
                                height: 44

                                RoundKey {
                                    anchors.verticalCenter: parent.verticalCenter
                                    size: 36
                                    glyph: stream.muted ? "\u{F075F}" : stream.icon ? "" : "\u{F057E}"
                                    glyphSize: 18
                                    onClicked: stream.modelData.audio.muted = !stream.muted

                                    IconImage {
                                        anchors.centerIn: parent
                                        visible: !stream.muted && stream.icon !== ""
                                        implicitSize: 26
                                        source: stream.icon
                                    }
                                }

                                PillSlider {
                                    x: 48
                                    y: 4
                                    width: parent.width - x
                                    height: 36
                                    numberSize: 14
                                    label: stream.name
                                    tone: Base16.sapphire
                                    muted: stream.muted
                                    value: stream.modelData.audio?.volume ?? 0
                                    onMoved: value => stream.modelData.audio.volume = value
                                }
                            }
                        }
                    }
                }

                ActionPill {
                    anchors {
                        right: parent.right
                        rightMargin: 14
                    }
                    y: streamList.y + streamList.height + 8
                    glyph: "\u{F066A}"
                    label: "Open mixer"
                    textSize: root.m.mono
                    onClicked: root.controls.openMixer()
                }
            }
        }

        GlassPiece {
            id: media

            readonly property var player: root.controls.player
            readonly property real length: root.controls.mediaLength

            function clock(seconds) {
                return Duration.formatClock(Math.floor(seconds) * 1000).replace(/^0/, "");
            }

            width: parent.width
            height: root.m.capsule
            visible: player !== null
            origin: root.origin
            transform: DropIn { piece: media; panel: root.panel; order: 3 }

            // the album art is the lens, the position its rim
            Item {
                x: 12
                y: 12
                width: root.m.lens
                height: root.m.lens

                ClippingRectangle {
                    anchors {
                        fill: parent
                        margins: 6
                    }
                    radius: width / 2
                    color: Qt.alpha(Theme.accClock, 0.16)

                    Sym {
                        anchors.centerIn: parent
                        text: "\u{F075A}"
                        font.pixelSize: 26
                        color: Theme.accClock
                    }

                    Image {
                        anchors.fill: parent
                        source: media.player?.trackArtUrl ?? ""
                        sourceSize: Qt.size(160, 160)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }

                ProgressRing {
                    anchors.fill: parent
                    progress: media.length > 0 ? root.controls.mediaPosition / media.length : 0
                }
            }

            Column {
                x: 12 + root.m.lens + 18
                anchors.verticalCenter: parent.verticalCenter
                width: keys.x - x - 14
                spacing: 1

                Label {
                    width: parent.width
                    text: media.player?.trackTitle ?? ""
                    elide: Text.ElideRight
                    font.pixelSize: root.m.name + 3
                }

                Item {
                    width: parent.width
                    height: artist.implicitHeight

                    Label {
                        id: artist

                        width: Math.min(implicitWidth, parent.width - (time.visible ? time.width + 12 : 0))
                        text: media.player?.trackArtist ?? ""
                        elide: Text.ElideRight
                        font.pixelSize: root.m.body
                        color: Base16.subtext0
                    }

                    Mono {
                        id: time

                        anchors.baseline: artist.baseline
                        x: artist.width > 0 ? artist.width + 12 : 0
                        visible: media.length > 0
                        text: `${media.clock(root.controls.mediaPosition)} / ${media.clock(media.length)}`
                        font.pixelSize: root.m.mono
                        color: Base16.subtext0
                    }
                }
            }

            Row {
                id: keys

                anchors {
                    right: parent.right
                    rightMargin: 18
                    verticalCenter: parent.verticalCenter
                }
                spacing: 8

                RoundKey {
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: "\u{F04AE}"
                    glyphSize: 22
                    onClicked: media.player?.previous()
                }

                RoundKey {
                    size: 60
                    glyph: root.controls.playing ? "\u{F03E4}" : "\u{F040A}"
                    glyphSize: 30
                    on: true
                    onClicked: media.player?.togglePlaying()
                }

                RoundKey {
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: "\u{F04AD}"
                    glyphSize: 22
                    onClicked: media.player?.next()
                }
            }
        }

        Item {
            id: clearRow

            width: parent.width
            height: root.hasNotes ? 36 : 0
            visible: root.hasNotes
            transform: DropIn { piece: clearRow; panel: root.panel; order: 4 }

            GlassPiece {
                id: clearBack

                anchors.right: parent.right
                width: clearPill.implicitWidth
                height: 36
                origin: Qt.point(root.origin.x, root.origin.y + clearRow.y)

                ActionPill {
                    id: clearPill

                    glyph: "\u{F05E9}"
                    label: root.host.query === "" ? "Clear all" : "Clear found"
                    textSize: root.m.mono
                    onClicked: root.panel.clear()
                }
            }
        }

        Flickable {
            id: list

            readonly property bool overflows: contentHeight > height + 1

            function reveal(item) {
                if (!item) return;
                const bottom = item.y + item.implicitHeight - height;
                glide.to = Math.max(0, Math.min(item.y, Math.max(contentY, bottom)));
                glide.restart();
            }

            width: parent.width
            height: Math.min(notes.implicitHeight, root.listRoom)
            visible: root.hasNotes
            contentWidth: width
            contentHeight: notes.implicitHeight
            onHeightChanged: if (root.host.current >= 0 && overflows) reveal(sheets.itemAt(root.host.current))
            interactive: overflows
            boundsBehavior: Flickable.StopAtBounds

            NumberAnimation {
                id: glide

                target: list
                property: "contentY"
                duration: 180
                easing.type: Easing.OutQuint
            }

            Column {
                id: notes

                width: list.width
                spacing: root.m.gap

                move: Transition {
                    enabled: root.panel.settled
                    NumberAnimation { property: "y"; duration: 260; easing.type: Easing.OutQuint }
                }

                Repeater {
                    id: sheets

                    // keys, because ScriptModel 0.3.2 gives rows with new objects each other's data on a removal
                    model: ScriptModel {
                        values: root.host.entries.map(entry => entry.key)
                    }

                    delegate: NoteSheet {
                        id: sheet

                        width: notes.width
                        panel: root.panel
                        viewTop: list.overflows ? list.contentY : 0
                        viewBottom: list.overflows ? list.contentY + list.height : Infinity
                        origin: Qt.point(root.origin.x, root.origin.y + list.y - list.contentY)
                        transform: DropIn { piece: sheet; panel: root.panel; order: 5 + sheet.index }
                        onSelectedChanged: if (selected) list.reveal(sheet)
                        onImplicitHeightChanged: if (selected) list.reveal(sheet)
                    }
                }
            }

            Rectangle {
                parent: list
                x: list.width + 8
                y: (list.height - height) * list.contentY / Math.max(1, list.contentHeight - list.height)
                visible: list.overflows
                width: 6
                height: Math.max(36, list.height * list.height / Math.max(1, list.contentHeight))
                radius: 3
                color: Qt.alpha(Base16.base05, 0.45)
                border.width: 1
                border.color: Qt.alpha(Base16.base00, 0.6)
            }
        }

        EmptySheet {
            id: empty

            width: parent.width
            panel: root.panel
            visible: !root.hasNotes
            origin: root.origin
            transform: DropIn { piece: empty; panel: root.panel; order: 4 }
        }

        // the next to-do, the running timer and the date; opens the tools
        GlassPiece {
            id: tools

            readonly property var next: root.openTodos[0] ?? null
            readonly property bool timing: ShellTimer.phase !== "idle"

            width: parent.width
            height: 80
            origin: root.origin
            hoverable: true
            onClicked: root.panel.show("tools")
            transform: DropIn { piece: tools; panel: root.panel; order: 5 + sheets.count }

            Item {
                x: 10
                y: 10
                width: 60
                height: 60

                ProgressRing {
                    anchors.fill: parent
                    progress: tools.timing && ShellTimer.durationMs > 0 ? ShellTimer.remainingMs / ShellTimer.durationMs : 0
                }

                Mono {
                    anchors.centerIn: parent
                    visible: tools.timing
                    text: Duration.formatClock(ShellTimer.remainingMs).replace(/^0/, "")
                    font.pixelSize: text.length > 5 ? 11 : 14
                    font.weight: Font.Bold
                    color: Theme.accClock
                }

                Sym {
                    anchors.centerIn: parent
                    visible: !tools.timing
                    text: "\u{F051B}"
                    font.pixelSize: 24
                    color: Theme.accClock
                }
            }

            Column {
                x: 86
                anchors.verticalCenter: parent.verticalCenter
                width: day.x - x - 14
                spacing: 2

                Label {
                    width: parent.width
                    text: tools.next?.text ?? "Nothing to do"
                    elide: Text.ElideRight
                    font.pixelSize: root.m.name
                }

                Row {
                    spacing: 10

                    Mono {
                        visible: text !== ""
                        text: root.panel.dueText(tools.next?.due ?? "")
                        font.pixelSize: root.m.mono
                        font.weight: Font.Bold
                    }

                    Mono {
                        readonly property int more: root.openTodos.length - 1

                        visible: text !== ""
                        text: more > 0 ? `${more} more to-do${more === 1 ? "" : "s"}` : more < 0 ? "Tools has the calendar and timer" : ""
                        font.pixelSize: root.m.mono
                        color: Base16.subtext0
                    }
                }
            }

            Rectangle {
                id: day

                anchors {
                    right: parent.right
                    rightMargin: 12
                    verticalCenter: parent.verticalCenter
                }
                width: dayRow.implicitWidth + 32
                height: 56
                radius: 28
                color: Qt.alpha(Base16.base02, 0.7)
                border.width: 1
                border.color: Qt.alpha(Base16.base05, 0.1)

                Row {
                    id: dayRow

                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    Sym {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u{F00ED}"
                        font.pixelSize: 20
                        color: Base16.subtext0
                    }

                    Column {
                        Label {
                            text: root.panel.dayLabel(root.panel.today)
                            font.pixelSize: 15
                        }

                        Mono {
                            text: `KW${Duration.weekNumber(root.panel.today.getFullYear(), root.panel.today.getMonth(), root.panel.today.getDate())}`
                            font.pixelSize: 12
                            color: Base16.subtext0
                        }
                    }
                }
            }
        }
    }
}
