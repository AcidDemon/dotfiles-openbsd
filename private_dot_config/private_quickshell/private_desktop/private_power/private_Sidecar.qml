import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs.bar
import qs.theme
import "../launcher/styles/sidecar"
import "../notifications/styles/sidecar" as Panel

// The launcher's sheet, grown down from the bar's power head: key rail, action column and a stage
// that shows what the selected action does to the open windows.
PanelWindow {
    id: root

    required property ShellScreen modelData
    readonly property real sw: modelData?.width ?? 1920
    readonly property real sh: modelData?.height ?? 1080
    readonly property bool sidecarBar: BarStyle.file === "Sidecar"
    // the window starts under the bar so the bar is never blurred; the Sidecar bar is drawn 56 high and shown at 6/7
    readonly property real barBottom: sidecarBar ? 56 * 6 / 7 : Theme.railMarginTop + Theme.railHeight
    readonly property var g: {
        const compact = sw < 3000;
        const m = compact
            ? { rail: 74, list: 520, stage: 940, pad: 44, head: 100, foot: 72, grp: 44, row: 88, R: 16, tile: 116, title: 104, query: 24, subs: 17, count: 72, heroW: 852, hgap: 30, descW: 640, wpad: 20, wicon: 30, wgap: 12, mapTop: 600 }
            : { rail: 88, list: 640, stage: 2560, pad: 64, head: 116, foot: 84, grp: 50, row: 104, R: 20, tile: 168, title: 168, query: 28, subs: 20, count: 96, heroW: 1280, hgap: 40, descW: 900, wpad: 28, wicon: 40, wgap: 18, mapTop: 484 };
        m.compact = compact;
        m.stage = Math.min(m.stage, Math.floor(sw * 0.75) - m.rail - m.list);
        m.heroW = Math.min(m.heroW, m.stage - 2 * m.pad);
        m.top = Theme.railMarginTop + Theme.railHeight + 12;
        m.sheet = m.rail + m.list + m.stage;
        // the facts sit beside the hero where the stage is wide enough, under it otherwise
        m.aside = m.stage >= 2 * m.pad + m.heroW + 96 + 900;
        if (!m.aside && !compact) m.mapTop = 760;
        return m;
    }
    readonly property color railBg: Theme.light ? Qt.tint(Theme.crust, Qt.alpha(Base16.base03, 0.5)) : Theme.crust
    readonly property color listBg: Theme.light ? Theme.crust : Base16.base01
    readonly property color stageBg: Base16.base00
    readonly property color card: Theme.light ? Theme.crust : Base16.base01
    readonly property color raised: Theme.light ? Base16.base00 : Base16.base02
    readonly property color lip: Theme.light ? Base16.base04 : Base16.base03
    readonly property color tileBg: Theme.light ? Theme.crust : Base16.base02
    readonly property color accent: Theme.accClock
    readonly property color danger: Base16.base08
    readonly property color dangerText: Theme.light ? Base16.base08 : Qt.hsla(Base16.base08.hslHue, 0.63, 0.73, 1)
    readonly property color dangerInk: Theme.light ? Qt.rgba(1, 1, 1, 1) : Base16.base06
    readonly property color dim: Theme.fgDim
    readonly property color faint: Base16.overlay0
    readonly property var groups: [["\u{F0004}", "Session"], ["\u{F04B2}", "Sleep"], ["\u{F0425}", "Power off"]]
    readonly property var actions: [
        { name: "lock", text: "Lock", key: Qt.Key_L, letter: "L", glyph: "\u{F033E}", hue: Theme.sapphire, group: 0, keep: true, about: "Screen locks, apps keep running", runs: "qs-lock", then: "Unlock with password or key", sub: "Session, stays as it is", desc: "Covers every screen with the lock and keeps all windows where they are." },
        { name: "logout", text: "Log out", key: Qt.Key_E, letter: "E", glyph: "\u{F0343}", hue: Base16.base0E, group: 0, keep: false, about: Niri.active ? "Ends the niri session" : "Ends the session", runs: "qs-logout", then: "Back to the greeter", sub: "Session, closes everything", desc: "Asks every window to close, then ends the session and returns to the login screen." },
        { name: "suspend", text: "Suspend", key: Qt.Key_U, letter: "U", glyph: "\u{F04B2}", hue: Theme.sky, group: 1, keep: true, about: "Sleep to RAM, wake on any key", runs: "systemctl suspend", then: "Wakes on any key", sub: "Sleep, session stays in memory", desc: "Memory stays powered, so everything is back the moment you press a key." },
        { name: "hibernate", text: "Hibernate", key: Qt.Key_H, letter: "H", glyph: "\u{F0717}", hue: Base16.base0C, group: 1, keep: true, about: "Sleep to disk, power off", runs: "systemctl hibernate", then: "Resumes from swap on next boot", sub: "Sleep, session written to disk", desc: "Writes memory to swap and powers off. The next boot resumes the session where you left it." },
        { name: "reboot", text: "Reboot", key: Qt.Key_R, letter: "R", glyph: "\u{F0709}", hue: Base16.base0A, group: 2, keep: false, guarded: true, about: "Restart now, 3 s to change your mind", runs: "systemctl reboot", then: "Machine restarts", after: "then the machine restarts", sub: "Power, guarded", desc: "Closes all windows and restarts. Starts a 3 s countdown; press R again to go at once." },
        { name: "shutdown", text: "Shut down", key: Qt.Key_S, letter: "S", glyph: "\u{F0425}", hue: Base16.base08, group: 2, keep: false, guarded: true, about: "Power off, 3 s to change your mind", runs: "systemctl poweroff", then: "Machine powers off", after: "then the machine powers off", sub: "Power, guarded", desc: "Closes all windows and powers off. Starts a 3 s countdown; press S again to go at once." }
    ]
    readonly property var rowTops: {
        let y = g.head, last = -1;
        return actions.map(a => {
            if (a.group !== last) {
                y += g.grp;
                last = a.group;
            }
            const top = y;
            y += g.row;
            return top;
        });
    }
    readonly property int hold: 3000

    property int focusIndex: 0
    // the action on the stage; it follows the focus once that rests
    property int shown: 0
    readonly property var current: actions[shown]
    property int counting: -1
    property real remaining: hold
    property real red: counting >= 0 ? 1 : 0
    property bool closing: false
    property string pending: ""
    property real uptime: 0
    property string host: ""

    readonly property var spaces: {
        if (!Niri.active) return [];
        const order = w => w.layout?.pos_in_scrolling_layout?.[0] ?? 0;
        return Niri.workspaces.slice()
            .sort((a, b) => (a.output ?? "").localeCompare(b.output ?? "") || a.idx - b.idx)
            .map(ws => ({
                label: ws.name ? `${ws.idx} ${ws.name}` : `${ws.idx}`,
                windows: Niri.windows.filter(w => w.workspace_id === ws.id).sort((a, b) => order(a) - order(b) || a.id - b.id)
            }))
            .filter(ws => ws.windows.length > 0);
    }
    readonly property int windowCount: Niri.active ? Niri.windows.length : ToplevelManager.toplevels.values.length

    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t);
    }

    function hue(action) {
        return Base16.muted ? Theme.muteTone : action.hue;
    }

    function span(seconds) {
        const m = Math.floor(seconds / 60), h = Math.floor(m / 60), d = Math.floor(h / 24);
        if (d > 0) return `${d} d ${h % 24} h`;
        return h > 0 ? `${h} h ${m % 60} min` : `${m} min`;
    }

    function close(name) {
        if (closing) return;
        closing = true;
        pending = name;
        if (name === "") cancel();
        else countdown.stop();
        openAnim.stop();
        closeAnim.start();
    }

    function finish() {
        // every screen has a window; only the first to finish acts, and closing destroys it, so the action goes first
        if (!Power.open) return;
        if (pending !== "") Power.run(pending);
        Power.open = false;
    }

    function cancel() {
        if (counting < 0) return;
        counting = -1;
        countdown.stop();
        refill.restart();
    }

    function activate(i) {
        if (closing) return;
        const action = actions[i];
        if (counting === i) return close(action.name);
        cancel();
        focusIndex = i;
        if (!action.guarded) return close(action.name);
        refill.stop();
        counting = i;
        countdown.restart();
    }

    function press(event) {
        if (closing || event.isAutoRepeat) return true;
        if ([Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R].includes(event.key)) return false;
        const i = actions.findIndex(a => a.key === event.key);
        const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space;
        if (counting >= 0) {
            if (i === counting || enter) close(actions[counting].name);
            else cancel();
        } else if (event.key === Qt.Key_Escape) close("");
        else if (i >= 0) activate(i);
        else if (enter) activate(focusIndex);
        else if (event.key === Qt.Key_Down || event.key === Qt.Key_Right || event.key === Qt.Key_Tab) focusIndex = (focusIndex + 1) % actions.length;
        else if (event.key === Qt.Key_Up || event.key === Qt.Key_Left || event.key === Qt.Key_Backtab) focusIndex = (focusIndex + actions.length - 1) % actions.length;
        else return false;
        return true;
    }

    screen: modelData
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    margins.top: barBottom - 1
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    // keeps the blur rules both compositors already have for wlogout
    WlrLayershell.namespace: "logout_dialog"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    Component.onCompleted: openAnim.start()
    Component.onDestruction: if (counting >= 0) Power.counting = false
    onCountingChanged: Power.counting = counting >= 0
    onFocusIndexChanged: rest.restart()

    Behavior on red {
        NumberAnimation { duration: root.counting >= 0 ? 120 : 160; easing.type: Easing.OutCubic }
    }

    FileView {
        // openbsd: no /proc, qs-procfs writes these (see Sys.qml)
        path: `${Tools.proc}/uptime`
        onLoaded: root.uptime = parseFloat(text()) || 0
    }

    FileView {
        path: `${Tools.proc}/hostname`
        onLoaded: root.host = text().trim()
    }

    Timer {
        id: rest

        interval: 60
        onTriggered: {
            if (root.shown === root.focusIndex) return;
            root.shown = root.focusIndex;
            swap.restart();
        }
    }

    NumberAnimation {
        id: countdown

        target: root
        property: "remaining"
        from: root.hold
        to: 0
        duration: root.hold
        onFinished: if (root.counting >= 0) root.close(root.actions[root.counting].name)
    }

    NumberAnimation {
        id: refill

        target: root
        property: "remaining"
        to: root.hold
        duration: 160
        easing.type: Easing.OutCubic
    }

    component Sym: Text {
        property real size: 22

        color: Theme.fg
        font.family: Theme.iconFamily
        font.pixelSize: size
        renderType: Text.NativeRendering
        verticalAlignment: Text.AlignVCenter
    }

    component Label: Txt {
        textFormat: Text.PlainText
        font.weight: Font.Normal
    }

    // a key cap with a darker lip, larger than the launcher's Kbd
    component Cap: Rectangle {
        id: cap

        property string text
        property color fill: root.raised
        property color ink: Theme.fg
        property bool flat: false

        width: Math.max(38, capLabel.implicitWidth + 20)
        height: 38
        radius: 10
        color: flat ? fill : root.lip

        Rectangle {
            width: parent.width
            height: parent.height - 3
            radius: parent.radius
            color: cap.fill
        }

        Txt {
            id: capLabel

            anchors.centerIn: parent
            anchors.verticalCenterOffset: cap.flat ? 0 : -1
            text: cap.text
            textFormat: Text.PlainText
            font.pixelSize: 16
            font.weight: Font.Bold
            color: cap.ink
        }
    }

    component ActionRow: Row {
        id: actionRow

        required property var action
        property color ink: Theme.fg
        property color glyphInk: root.hue(action)
        property color subInk: root.dim

        spacing: 18

        Sym {
            anchors.verticalCenter: parent.verticalCenter
            width: 30
            text: actionRow.action.glyph
            size: 28
            color: actionRow.glyphInk
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter

            Txt {
                height: 26
                text: actionRow.action.text
                textFormat: Text.PlainText
                font.pixelSize: 20
                font.weight: Font.DemiBold
                color: actionRow.ink
            }

            Label {
                height: 20
                text: actionRow.action.about
                font.pixelSize: 14
                color: actionRow.subInk
            }
        }
    }

    component Hint: Row {
        id: hint

        property var keys: []
        property string label
        property real size: 13

        spacing: 8

        Repeater {
            model: hint.keys

            delegate: Kbd {
                required property string modelData

                y: (hint.height - height) / 2
                text: modelData
                fill: root.raised
            }
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: hint.label
            font.pixelSize: hint.size
            color: root.dim
        }
    }

    component GroupLabel: Row {
        id: groupLabel

        property string glyph
        property string text

        spacing: 10

        Sym {
            anchors.verticalCenter: parent.verticalCenter
            text: groupLabel.glyph
            size: 16
            color: root.faint
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: groupLabel.text
            font.pixelSize: 14
            color: root.faint
        }
    }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => event.accepted = root.press(event)
    }

    Rectangle {
        id: veil

        y: 1
        width: parent.width
        height: parent.height - 1
        opacity: 0
        color: Theme.light ? Qt.alpha(Base16.base00, 0.4) : Qt.alpha(Theme.crust, 0.55)

        MouseArea {
            anchors.fill: parent
            onClicked: root.close("")
        }
    }

    // drops from the bar's power head to the sheet
    Item {
        id: neck

        property real drop: 0

        z: 4
        visible: root.sidecarBar
        width: root.g.rail + 10
        height: drop

        Rectangle {
            width: root.g.rail
            height: parent.height
            color: root.railBg
        }

        Panel.Fillet {
            x: root.g.rail
            y: 1
            size: Math.min(10, neck.drop - 1)
            visible: size > 0
            rotation: 180
            color: root.railBg
        }
    }

    Item {
        id: sheet

        y: root.g.top - root.barBottom + 1
        width: root.g.sheet
        height: parent.height - y

        Rectangle {
            id: stage

            x: root.g.rail + root.g.list
            z: 1
            width: root.g.stage
            height: parent.height
            color: root.stageBg
            topRightRadius: root.g.R
            transform: Translate {
                id: stageShift

                x: -(root.g.sheet + 140)
            }

            // a soft shadow onto the veiled desktop, and a hairline edge
            Rectangle {
                x: parent.width
                width: 120
                height: parent.height
                gradient: Gradient {
                    orientation: Gradient.Horizontal

                    GradientStop { position: 0; color: Qt.alpha(Theme.crust, Theme.light ? 0.3 : 0.55) }
                    GradientStop { position: 1; color: Qt.alpha(Theme.crust, 0) }
                }
            }

            Rectangle {
                x: parent.width
                y: root.g.R
                width: 1
                height: parent.height - root.g.R
                color: Qt.alpha(Base16.base03, 0.7)
            }

            MouseArea {
                anchors.fill: parent
            }

            Item {
                id: content

                property real drift: 14

                anchors.fill: parent
                opacity: 0
                transform: Translate { x: content.drift }

                Row {
                    id: hero

                    readonly property bool live: root.counting >= 0 && root.counting === root.shown
                    readonly property real textWidth: root.g.heroW - root.g.tile - root.g.hgap

                    x: root.g.pad
                    y: root.g.pad + 8
                    spacing: root.g.hgap

                    Rectangle {
                        width: root.g.tile
                        height: root.g.tile
                        radius: root.g.tile * 0.22
                        color: root.mix(root.tileBg, root.danger, root.shown === root.focusIndex ? root.red : 0)

                        Sym {
                            anchors.centerIn: parent
                            text: root.current.glyph
                            size: root.g.tile * 0.5
                            color: root.mix(root.hue(root.current), root.dangerInk, root.shown === root.focusIndex ? root.red : 0)
                        }
                    }

                    Column {
                        width: hero.textWidth

                        Title {
                            width: parent.width
                            // CSS line boxes of 0.9 of the size, which centre the glyphs; Qt's are taller and start at the top
                            height: root.g.title * 0.9
                            topPadding: -root.g.title * 0.135
                            text: root.current.text
                            font.pixelSize: root.g.title
                        }

                        Column {
                            visible: !hero.live
                            width: parent.width
                            topPadding: 14
                            spacing: 6

                            Label {
                                text: root.current.sub
                                font.pixelSize: root.g.subs
                                color: root.dim
                            }

                            Label {
                                width: Math.min(root.g.descW, parent.width)
                                text: root.current.desc
                                font.pixelSize: root.g.subs
                                wrapMode: Text.WordWrap
                                lineHeight: 1.45
                            }
                        }

                        Column {
                            visible: hero.live
                            width: parent.width
                            topPadding: 12
                            spacing: 20

                            Row {
                                spacing: 22

                                Title {
                                    id: seconds

                                    height: root.g.count * 0.9
                                    topPadding: -root.g.count * 0.24
                                    text: `in ${(root.remaining / 1000).toFixed(1)} s`
                                    font.pixelSize: root.g.count
                                    font.features: ({ "tnum": 1 })
                                    color: root.dangerText
                                }

                                Label {
                                    anchors.baseline: seconds.baseline
                                    text: root.current.after ?? ""
                                    font.pixelSize: root.g.subs
                                    color: root.dim
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 12
                                radius: 6
                                color: Theme.light ? Theme.crust : root.raised

                                Rectangle {
                                    anchors.right: parent.right
                                    width: parent.width * root.remaining / root.hold
                                    height: parent.height
                                    radius: 6
                                    color: root.danger
                                }
                            }

                            Row {
                                spacing: 36

                                Hint {
                                    keys: [root.current.letter]
                                    label: "now"
                                    size: 15
                                }

                                Hint {
                                    keys: ["Esc"]
                                    label: "or any other key: cancel"
                                    size: 15
                                }
                            }
                        }

                        Item {
                            visible: !root.g.aside
                            width: 1
                            height: 30
                        }

                        Loader {
                            active: !root.g.aside
                            width: parent.width
                            sourceComponent: stageFacts
                        }
                    }
                }

                Loader {
                    x: root.g.pad + root.g.heroW + 96
                    y: root.g.pad + 40
                    width: 900
                    active: root.g.aside
                    sourceComponent: stageFacts
                }

                Component {
                    id: stageFacts

                    Facts {
                        sc: root
                        boxWidth: parent?.width ?? 900
                        facts: [
                            ["Key", root.current.guarded ? `${root.current.letter} twice, or hold 3 s` : root.current.letter, !root.current.guarded],
                            ["Runs", root.current.runs, true],
                            ["Then", root.current.then]
                        ]
                    }
                }
            }

            // the open windows and what the action does to them; only the header and outlines change
            Rectangle {
                id: wins

                readonly property bool closes: !root.current.keep
                readonly property bool live: closes && root.counting >= 0 && root.counting === root.shown

                x: root.g.pad
                y: root.g.mapTop
                width: parent.width - 2 * root.g.pad
                height: Niri.active && root.spaces.length > 0 ? parent.height - root.g.foot - (root.g.compact ? 24 : 32) - y : header.height + 2 * root.g.wpad
                radius: 22
                color: root.card
                opacity: 0

                Row {
                    id: header

                    x: root.g.wpad + 2
                    y: root.g.wpad
                    height: 20
                    spacing: 10

                    Sym {
                        anchors.verticalCenter: parent.verticalCenter
                        text: wins.closes ? "\u{F05AD}" : "\u{F012C}"
                        size: 16
                        color: wins.live ? root.dangerText : root.dim
                    }

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.windowCount === 0 ? "No open windows"
                            : !wins.closes ? "Open windows stay as they are"
                            : root.g.compact || root.spaces.length === 0 ? `Closes ${root.windowCount} windows`
                            : `Closes ${root.windowCount} windows on ${root.spaces.length} workspaces`
                        font.pixelSize: 15
                        color: wins.live ? root.dangerText : root.dim
                    }
                }

                Row {
                    id: map

                    x: root.g.wpad
                    y: header.y + header.height + 20
                    width: parent.width - 2 * root.g.wpad
                    height: parent.height - y - root.g.wpad - (root.g.compact ? 0 : 2)
                    spacing: root.g.wgap
                    visible: height > 60

                    Repeater {
                        model: root.spaces

                        delegate: Column {
                            id: space

                            required property var modelData
                            readonly property var shownWindows: modelData.windows.slice(0, 4)
                            readonly property real tileHeight: (height - 34 - (shownWindows.length - 1) * 12) / shownWindows.length

                            width: (map.width - (root.spaces.length - 1) * map.spacing) / root.spaces.length
                            height: map.height
                            spacing: 12

                            Label {
                                height: 22
                                text: space.modelData.windows.length > 4 ? `${space.modelData.label}  +${space.modelData.windows.length - 4}` : space.modelData.label
                                font.pixelSize: 14
                                color: root.dim
                            }

                            Repeater {
                                model: space.shownWindows

                                delegate: Rectangle {
                                    id: tile

                                    required property var modelData
                                    readonly property var entry: DesktopEntries.heuristicLookup(modelData.app_id ?? "")

                                    width: space.width
                                    height: space.tileHeight
                                    radius: 16
                                    color: root.raised
                                    opacity: wins.closes ? 0.55 : 1

                                    Behavior on opacity {
                                        NumberAnimation { duration: 120 }
                                    }

                                    IconImage {
                                        x: root.g.compact ? 16 : 20
                                        y: root.g.compact ? 14 : 18
                                        implicitSize: root.g.wicon
                                        source: Quickshell.iconPath(tile.entry?.icon ?? tile.modelData.app_id ?? "", true)
                                    }

                                    Column {
                                        x: root.g.compact ? 16 : 20
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: root.g.compact ? 14 : 18
                                        width: parent.width - 2 * x

                                        Txt {
                                            width: parent.width
                                            text: tile.modelData.title ?? ""
                                            textFormat: Text.PlainText
                                            elide: Text.ElideRight
                                            font.pixelSize: 16
                                            font.weight: Font.DemiBold
                                        }

                                        Label {
                                            width: parent.width
                                            text: tile.entry?.name ?? tile.modelData.app_id ?? ""
                                            elide: Text.ElideRight
                                            font.pixelSize: 14
                                            color: root.dim
                                        }
                                    }

                                    Shape {
                                        anchors.fill: parent
                                        visible: wins.closes
                                        preferredRendererType: Shape.CurveRenderer

                                        ShapePath {
                                            strokeColor: wins.live ? root.danger : root.faint
                                            strokeWidth: 2
                                            strokeStyle: ShapePath.DashLine
                                            dashPattern: [3, 2]
                                            fillColor: "transparent"

                                            PathRectangle {
                                                x: 1
                                                y: 1
                                                width: tile.width - 2
                                                height: tile.height - 2
                                                radius: 15
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Item {
                x: root.g.pad
                y: parent.height - root.g.foot
                width: parent.width - 2 * root.g.pad
                height: root.g.foot

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Base16.base02
                }

                Rectangle {
                    readonly property bool live: root.counting >= 0 && root.counting === root.shown

                    anchors.verticalCenter: parent.verticalCenter
                    width: button.implicitWidth + 28
                    height: 44
                    radius: 12
                    color: Theme.light ? Theme.crust : root.raised
                    border.width: 2
                    border.color: live ? root.danger : root.accent
                    opacity: content.opacity

                    Row {
                        id: button

                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 12

                        Kbd {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "↵"
                            fill: root.raised
                        }

                        Txt {
                            anchors.verticalCenter: parent.verticalCenter
                            text: parent.parent.live ? `${root.current.text} now` : root.current.text
                            textFormat: Text.PlainText
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.activate(root.shown)
                    }
                }

                Label {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: `${root.shown + 1} of ${root.actions.length}`
                    font.pixelSize: 14
                    color: root.dim
                    opacity: content.opacity
                }
            }
        }

        Rectangle {
            id: list

            x: root.g.rail
            z: 2
            width: root.g.list
            height: parent.height
            color: root.listBg
            transform: Translate {
                id: listShift

                x: -(root.g.rail + root.g.list)
            }

            MouseArea {
                anchors.fill: parent
            }

            Item {
                x: 30
                width: parent.width - 60
                height: root.g.head

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 16

                    Sym {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u{F0343}"
                        color: root.dim
                    }

                    Txt {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Leave session"
                        textFormat: Text.PlainText
                        font.pixelSize: root.g.query
                    }
                }

                Label {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.uptime > 0
                    text: `up ${root.span(root.uptime)}`
                    font.pixelSize: 15
                    color: root.dim
                }
            }

            Repeater {
                model: root.groups

                delegate: GroupLabel {
                    required property var modelData
                    required property int index

                    x: 30
                    y: root.rowTops[root.actions.findIndex(a => a.group === index)] - root.g.grp + 10 + (root.g.grp - 10 - height) / 2
                    glyph: modelData[0]
                    text: modelData[1]
                }
            }

            Plug {
                id: plug

                y: root.rowTops[root.focusIndex]
                width: parent.width
                height: root.g.row
                color: root.mix(root.accent, root.raised, root.red)
                spine: true
                spineColor: root.mix(root.accent, root.danger, root.red)

                Behavior on y {
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }
            }

            Repeater {
                model: root.actions

                delegate: Item {
                    id: row

                    required property var modelData
                    required property int index
                    readonly property bool selected: root.focusIndex === index

                    z: 1
                    y: root.rowTops[index]
                    width: list.width
                    height: root.g.row

                    ActionRow {
                        x: 30
                        anchors.verticalCenter: parent.verticalCenter
                        action: row.modelData
                        ink: row.selected && root.counting < 0 ? Theme.onAccent : Theme.fg
                        glyphInk: row.selected && root.counting < 0 ? Theme.onAccent : root.hue(row.modelData)
                        subInk: row.selected && root.counting < 0 ? Qt.alpha(Theme.onAccent, 0.78) : root.dim
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: if (root.counting < 0 && !root.closing) root.focusIndex = row.index
                        onClicked: root.activate(row.index)
                    }
                }
            }

            // the countdown: the red part of the plug drains towards the stage, over a raised copy
            Item {
                id: drain

                readonly property real edge: 14 + (1 - root.remaining / root.hold) * (list.width - 14)

                z: 2
                x: edge
                y: plug.y - plug.fillet
                width: list.width - edge
                height: root.g.row + 2 * plug.fillet
                clip: true
                visible: root.red > 0
                opacity: root.red

                Plug {
                    x: -drain.x
                    y: plug.fillet
                    width: list.width
                    height: root.g.row
                    color: root.danger
                }

                ActionRow {
                    x: 30 - drain.x
                    y: plug.fillet + (root.g.row - height) / 2
                    action: root.actions[root.focusIndex]
                    ink: root.dangerInk
                    glyphInk: root.dangerInk
                    subInk: Qt.alpha(root.dangerInk, 0.78)
                }
            }

            GroupLabel {
                id: sessionLabel

                x: 30
                y: sessionFacts.y - 36
                glyph: "\u{F0004}"
                text: "This session"
            }

            Facts {
                id: sessionFacts

                x: 30
                y: parent.height - root.g.foot - 22 - rowSpacing - height
                sc: root
                boxWidth: parent.width - 60
                facts: [
                    ["User", Quickshell.env("USER") ?? ""],
                    ["Host", root.host],
                    ["Session", Niri.active ? "niri" : (Quickshell.env("XDG_CURRENT_DESKTOP") ?? "")],
                    ["Uptime", root.span(root.uptime)],
                    Sys.battery ? ["Battery", `${Sys.battery.capacity} %, ${Sys.battery.timeTo.replace(/^Empty in /, "")}`] : ["Load", Sys.load.toFixed(2)]
                ]
            }

            Item {
                x: 30
                y: parent.height - root.g.foot
                width: parent.width - 60
                height: root.g.foot

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Base16.base02
                }

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 14

                    Hint {
                        keys: ["↑", "↓"]
                        label: "select"
                    }

                    Hint {
                        keys: ["↵"]
                        label: "run"
                    }

                    Row {
                        spacing: 8

                        Hint {
                            keys: ["L"]
                            label: "…"
                        }

                        Hint {
                            keys: ["S"]
                            label: "direct"
                        }
                    }
                }
            }
        }

        Rectangle {
            id: rail

            z: 3
            width: root.g.rail
            height: parent.height
            color: root.railBg
            transform: Translate {
                id: railShift

                x: -root.g.rail
            }

            MouseArea {
                anchors.fill: parent
            }

            Sym {
                anchors.horizontalCenter: parent.horizontalCenter
                y: root.g.head / 2 - height / 2
                text: "\u{F0425}"
                color: root.counting >= 0 ? root.dangerText : root.accent

                Behavior on color {
                    ColorAnimation { duration: 120 }
                }
            }

            Repeater {
                model: root.actions

                delegate: Cap {
                    id: railKey

                    required property var modelData
                    required property int index
                    readonly property real on: root.focusIndex === index ? 1 : 0

                    x: (root.g.rail - width) / 2
                    y: root.rowTops[index] + root.g.row / 2 - height / 2
                    text: modelData.letter
                    flat: on > 0
                    fill: on > 0 ? root.mix(root.accent, root.danger, root.red) : root.raised
                    ink: on > 0 ? root.mix(Theme.onAccent, root.dangerInk, root.red) : Theme.fg

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.activate(railKey.index)
                    }
                }
            }

            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - root.g.foot / 2 - 21
                spacing: 4

                Kbd {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Esc"
                    fill: root.raised
                }

                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "close"
                    font.pixelSize: 11
                    color: root.dim
                }
            }

            MouseArea {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - root.g.foot
                width: parent.width
                height: root.g.foot
                onClicked: root.close("")
            }
        }
    }

    // the neck drops from the head, then the sheet unfolds column by column as the launcher's does
    ParallelAnimation {
        id: openAnim

        NumberAnimation { target: veil; property: "opacity"; to: 1; duration: 220; easing.type: Easing.OutCubic }
        NumberAnimation { target: neck; property: "drop"; to: sheet.y + 1; duration: 80; easing.type: Easing.OutCubic }

        SequentialAnimation {
            PauseAnimation { duration: 80 }
            NumberAnimation { target: railShift; property: "x"; to: 0; duration: 220; easing.type: Easing.OutQuint }
        }

        SequentialAnimation {
            PauseAnimation { duration: 120 }
            NumberAnimation { target: listShift; property: "x"; to: 0; duration: 260; easing.type: Easing.OutQuint }
        }

        SequentialAnimation {
            PauseAnimation { duration: 150 }
            NumberAnimation { target: stageShift; property: "x"; to: 0; duration: 300; easing.type: Easing.OutQuint }
        }

        SequentialAnimation {
            PauseAnimation { duration: 230 }

            ParallelAnimation {
                NumberAnimation { target: content; property: "opacity"; to: 1; duration: 220 }
                NumberAnimation { target: wins; property: "opacity"; to: 1; duration: 220 }
                NumberAnimation { target: content; property: "drift"; to: 0; duration: 260; easing.type: Easing.OutCubic }
            }
        }
    }

    SequentialAnimation {
        id: closeAnim

        ParallelAnimation {
            NumberAnimation { target: stageShift; property: "x"; to: -(root.g.sheet + 140); duration: 170; easing.type: Easing.InCubic }

            SequentialAnimation {
                PauseAnimation { duration: 30 }
                NumberAnimation { target: listShift; property: "x"; to: -(root.g.rail + root.g.list); duration: 160; easing.type: Easing.InCubic }
            }

            SequentialAnimation {
                PauseAnimation { duration: 70 }
                NumberAnimation { target: railShift; property: "x"; to: -root.g.rail; duration: 150; easing.type: Easing.InCubic }
            }
        }

        ParallelAnimation {
            NumberAnimation { target: neck; property: "drop"; to: 0; duration: 80; easing.type: Easing.InCubic }
            NumberAnimation { target: veil; property: "opacity"; to: 0; duration: 220 }
        }

        ScriptAction { script: root.finish() }
    }

    // a new action drifts onto the stage once the focus rests
    ParallelAnimation {
        id: swap

        NumberAnimation { target: content; property: "opacity"; from: 0; to: 1; duration: 90 }
        NumberAnimation { target: content; property: "drift"; from: 14; to: 0; duration: 120; easing.type: Easing.OutCubic }
    }
}
