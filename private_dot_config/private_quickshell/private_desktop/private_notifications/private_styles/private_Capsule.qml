import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.bar
import qs.theme
import "capsule"
import "../Notify.js" as Notify
import "../Todo.js" as Todo

// the Capsule launcher hung under the bar: a control capsule and a column of separate frosted pieces;
// Tools swaps everything below the capsule, and what is typed there becomes a to-do
Item {
    id: root

    required property var host
    readonly property var controls: host.controls
    readonly property bool compact: host.screen.width < 3000
    readonly property var m: compact
        ? { column: 540, top: 14, right: 20, gap: 11, inset: 20, capsule: 80, lens: 58, display: 30, name: 17, body: 15, mono: 12, label: 13, chip: 50, icon: 38, sheet: 26, row: 52, slider: 56, cell: 46 }
        : { column: 680, top: 20, right: 24, gap: 14, inset: 24, capsule: 96, lens: 72, display: 38, name: 19, body: 16, mono: 13, label: 14, chip: 60, icon: 44, sheet: 30, row: 60, slider: 64, cell: 54 }
    readonly property real columnX: host.screen.width - m.right - m.column
    readonly property real columnY: Theme.railMarginTop + Theme.railHeight + m.top
    readonly property real belowY: columnY + m.capsule + m.gap
    // the height everything below the control capsule may take
    readonly property real room: host.screen.height - belowY - m.right

    readonly property var locale: Qt.locale("de_DE")
    readonly property date today: clock.date
    readonly property var segments: [
        { id: "all", label: "All", glyph: "\u{F009A}" },
        { id: "apps", label: "Apps", glyph: "\u{F0328}" },
        { id: "tools", label: "Tools", glyph: "\u{F00ED}" }
    ]
    property string segment: "all"
    // the one on screen; follows once the old one has rolled up
    property string shownSegment: "all"
    readonly property bool writing: segment === "tools"
    // the to-do draft while the filter is shown, the filter while the draft is
    property string parked: ""

    property bool mixerOpen: false
    property var unrolled: ({})
    // the entry that is just being dismissed, or * for all of them
    property string folding: ""

    readonly property var appGroups: Notifs.groups.filter(group => Notify.matchesEntry(group, host.query))
    // null, because an app without a name has an empty key
    property var appKey: null
    readonly property int appIndex: Math.max(0, appGroups.findIndex(group => group.key === appKey))

    property string due: ""
    property int todoId: -1
    readonly property int todoIndex: Todos.sorted.findIndex(item => item.id === todoId)

    // the pieces drop in one after the other; on the way out they roll up, then the capsule fades
    property bool up: false
    property real presence: up ? 1 : 0
    property real grown: up ? 1 : 0
    property real reveal: 1
    property bool settled: false
    readonly property int closeDuration: 280
    // the blur cannot fade: it comes once for all pieces, while they are half there
    property bool lit: false
    property Region blurRegion: Region {
        regions: !root.lit || root.presence < 0.5 ? []
            : [capsule.region, ...(root.reveal > 0.8 ? view.item?.glass ?? [] : [])]
    }

    function weekday(day) {
        return locale.dayName(day, Locale.ShortFormat).replace(".", "");
    }

    function monthShort(month) {
        return locale.monthName(month, Locale.ShortFormat).replace(".", "");
    }

    function dayLabel(date) {
        return `${weekday(date.getDay())} ${date.getDate()}. ${monthShort(date.getMonth())}`;
    }

    function dueText(iso) {
        if (!iso) return "";
        if (iso === Todos.today || iso === Todo.addDays(Todos.today, 1)) return Todo.dueLabel(iso, Todos.today);
        const label = dayLabel(new Date(`${iso}T12:00`));
        return iso < Todos.today ? `overdue, ${label}` : label;
    }

    function show(name) {
        if (name === segment) return;
        if ((name === "tools") !== writing) {
            const text = host.query;
            host.setQuery(parked);
            parked = text;
        } else {
            host.focusKeys();
        }
        segment = name;
        swap.restart();
    }

    function showApp(group) {
        if (!group) return;
        show("all");
        host.setQuery("");
        host.select(host.entries.find(entry => entry.app === group.key));
    }

    function clearApp(group) {
        if (!group) return;
        const index = appGroups.indexOf(group);
        appKey = (appGroups[index + 1] ?? appGroups[index - 1])?.key ?? null;
        for (const n of group.items.slice()) n.dismiss();
    }

    function toggleUnrolled(entry) {
        if (entry) unrolled = Object.assign({}, unrolled, { [entry.key]: !unrolled[entry.key] });
    }

    // the sheet folds first; a second dismissal does not wait for the first one
    function finishFold() {
        foldTimer.stop();
        const key = folding;
        folding = "";
        if (key === "*") host.clear();
        else if (key !== "") host.dismiss(host.entries.find(entry => entry.key === key));
    }

    function dismiss(entry) {
        if (folding !== "") finishFold();
        if (!entry || !host.entries.includes(entry)) return;
        folding = entry.key;
        foldTimer.start();
    }

    // a click or Enter with nothing to run only dismisses, so the sheet folds for it as well
    function open(entry, action) {
        if (action || entry.newest.resident || entry.items.length > 1) Notifs.activate(entry.newest, action);
        else dismiss(entry);
    }

    function clear() {
        if (folding !== "") finishFold();
        if (host.entries.length === 0) return;
        folding = "*";
        foldTimer.start();
    }

    function addTodo() {
        const text = host.query.trim();
        if (text === "") return;
        Todos.add(text, due);
        due = "";
        host.setQuery("");
    }

    function moveTodo(delta) {
        const list = Todos.sorted;
        if (list.length === 0) return;
        const from = todoIndex < 0 ? (delta > 0 ? -1 : list.length) : todoIndex;
        todoId = list[Math.max(0, Math.min(list.length - 1, from + delta))].id;
    }

    function removeTodo(id) {
        const list = Todos.sorted;
        const index = list.findIndex(item => item.id === id);
        if (id === todoId) todoId = (list[index + 1] ?? list[index - 1])?.id ?? -1;
        Todos.remove(id);
    }

    function keyPressed(event) {
        const key = event.key;
        const ctrl = event.modifiers & Qt.ControlModifier;
        const enter = key === Qt.Key_Return || key === Qt.Key_Enter;
        const step = key === Qt.Key_Down || (ctrl && key === Qt.Key_J) ? 1 : key === Qt.Key_Up || (ctrl && key === Qt.Key_K) ? -1 : 0;

        if (key === Qt.Key_Tab || key === Qt.Key_Backtab) {
            const index = segments.findIndex(s => s.id === segment);
            show(segments[(index + (key === Qt.Key_Tab ? 1 : segments.length - 1)) % segments.length].id);
            return true;
        }
        // a filter or a to-do never starts with a space
        if (key === Qt.Key_Space && host.query === "") {
            if (segment === "all" && host.currentEntry) toggleUnrolled(host.currentEntry);
            return true;
        }
        if (segment === "all") {
            if (enter && host.entries.length === 0 && host.query === "" && Notifs.dnd) Notifs.toggleDnd();
            else if (enter && host.currentEntry) open(host.currentEntry, host.enterAction(host.currentEntry));
            else if (key === Qt.Key_Delete && event.modifiers & Qt.ShiftModifier) clear();
            else if (key === Qt.Key_Delete) dismiss(host.currentEntry);
            else return false;
            return true;
        }
        // digits are text here, not the hidden selection's buttons
        if (key >= Qt.Key_1 && key <= Qt.Key_9) {
            event.accepted = event.modifiers & Qt.AltModifier;
            return true;
        }
        if (segment === "apps") {
            const group = appGroups[appIndex];
            if (step !== 0) appKey = appGroups[Math.max(0, Math.min(appGroups.length - 1, appIndex + step))]?.key ?? null;
            else if (enter) showApp(group);
            else if (key === Qt.Key_Delete && !(event.modifiers & Qt.ShiftModifier)) clearApp(group);
            else return false;
            return true;
        }
        // while one is being written, the selection in the list is neither shown nor touched
        const drafting = host.query.trim() !== "";
        if (enter && drafting) addTodo();
        else if (step !== 0 || enter || key === Qt.Key_Delete) {
            if (drafting) return true;
            if (step !== 0) moveTodo(step);
            else if (todoIndex >= 0) enter ? Todos.toggle(todoId) : removeTodo(todoId);
        }
        else if (key === Qt.Key_Escape && (host.query !== "" || due !== "")) {
            due = "";
            host.setQuery("");
        }
        else if (key === Qt.Key_Backspace && host.query === "") due = "";
        else return false;
        return true;
    }

    Component.onCompleted: up = true

    Connections {
        target: root.host

        function onClosingChanged() {
            swap.stop();
            if (root.host.closing) {
                leave.start();
            } else {
                leave.stop();
                root.reveal = 1;
                root.up = true;
            }
        }
    }

    Behavior on presence {
        id: presenceFade

        NumberAnimation { duration: presenceFade.targetValue === 0 ? 120 : 200; easing.type: Easing.OutCubic }
    }

    // floating free of every edge, so it may spring a little
    Behavior on grown {
        id: growth

        NumberAnimation {
            duration: growth.targetValue === 0 ? 120 : 320
            easing.type: growth.targetValue === 0 ? Easing.InCubic : Easing.OutBack
            easing.overshoot: 1.1
        }
    }

    SequentialAnimation {
        id: leave

        NumberAnimation { target: root; property: "reveal"; to: 0; duration: 140; easing.type: Easing.InCubic }
        PropertyAction { target: root; property: "up"; value: false }
    }

    // the old pieces roll up into the capsule, the new ones unroll
    SequentialAnimation {
        id: swap

        NumberAnimation { target: root; property: "reveal"; to: 0; duration: 140; easing.type: Easing.InCubic }
        ScriptAction { script: root.shownSegment = root.segment }
        NumberAnimation { target: root; property: "reveal"; to: 1; duration: 260; easing.type: Easing.OutQuint }
    }

    Timer {
        interval: 200
        running: true
        onTriggered: root.lit = true
    }

    Timer {
        interval: 600
        running: true
        onTriggered: root.settled = true
    }

    Timer {
        id: foldTimer

        interval: 140
        onTriggered: root.finishFold()
    }

    SystemClock {
        id: clock

        precision: SystemClock.Hours
    }

    // a soft spotlight behind the column only; an ellipse is a circle scaled in y
    Shape {
        id: spot

        readonly property real rx: root.m.column * 1.6
        readonly property real ry: root.height * 0.92
        readonly property color tone: Theme.light ? Qt.alpha(Base16.base00, 0.52) : Qt.alpha(Theme.crust, root.compact ? 0.56 : 0.46)

        x: root.columnX + root.m.column / 2 - rx
        width: root.width - x
        height: root.height * rx / Math.max(1, ry)
        opacity: root.presence
        transform: Scale {
            yScale: spot.ry / spot.rx
        }

        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: spot.rx
                centerY: root.height * 0.42 * spot.rx / Math.max(1, spot.ry)
                centerRadius: spot.rx
                focalX: centerX
                focalY: centerY

                GradientStop { position: 0; color: spot.tone }
                GradientStop { position: 1; color: Qt.alpha(spot.tone, 0) }
            }

            PathRectangle {
                width: spot.width
                height: spot.height
            }
        }
    }

    // the gaps between the pieces are still the panel: a near miss does not close it
    MouseArea {
        x: root.columnX
        y: root.columnY
        width: root.m.column
        height: root.belowY - root.columnY + view.height
        onClicked: root.host.focusKeys()
    }

    Loader {
        id: view

        x: root.columnX
        y: root.belowY
        width: root.m.column
        opacity: root.reveal
        sourceComponent: ({ all: allView, apps: appsView, tools: toolsView })[root.shownSegment]
        transform: Scale {
            origin.y: -root.m.capsule / 2
            yScale: 0.4 + 0.6 * root.reveal
        }
    }

    Component {
        id: allView

        AllView { panel: root }
    }

    Component {
        id: appsView

        AppsView { panel: root }
    }

    Component {
        id: toolsView

        ToolsView { panel: root }
    }

    GlassPiece {
        id: capsule

        x: root.columnX
        y: root.columnY - 16 * (1 - root.grown)
        width: root.m.column
        height: root.m.capsule
        ring: Qt.alpha(Theme.accClock, 0.6)
        opacity: root.presence
        scale: 0.95 + 0.05 * root.grown
        transformOrigin: Item.Top
        onClicked: root.host.focusKeys()

        Rectangle {
            id: lens

            x: 12
            y: 12
            width: root.m.lens
            height: width
            radius: width / 2
            color: Qt.alpha(Theme.accClock, 0.16)

            Text {
                anchors.centerIn: parent
                text: Notifs.count > 99 ? "99+" : Notifs.count
                color: Theme.accClock
                font.family: Theme.fontFamily
                font.pixelSize: Math.round(root.m.lens * (text.length > 2 ? 0.32 : 0.46))
                font.weight: Font.Bold
            }
        }

        Item {
            id: display

            readonly property string typed: root.host.query
            // "Donnerstag 24. Sep" is too long for the laptop
            readonly property string dateLine: {
                const short = root.dayLabel(root.today);
                const long = short.replace(/^\S+/, root.locale.dayName(root.today.getDay()));
                return metrics.advanceWidth(long) <= width ? long : short;
            }
            readonly property bool caret: typed !== "" || root.writing

            x: lens.x + lens.width + 20
            width: divider.x - x - 12
            height: parent.height
            clip: true

            FontMetrics {
                id: metrics

                font: line.font
            }

            Row {
                // the end stays in view, the caret is always there
                x: Math.min(0, display.width - width)
                height: parent.height
                spacing: 3

                Label {
                    id: line

                    height: parent.height
                    visible: text !== ""
                    text: display.caret ? display.typed : display.dateLine
                    font.pixelSize: root.m.display
                    font.weight: Font.Light
                    font.letterSpacing: -root.m.display * 0.01
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: display.caret
                    width: 3
                    height: Math.round(root.m.display * 1.05)
                    radius: 1.5
                    color: Theme.accClock
                }

                Label {
                    height: parent.height
                    visible: root.writing && display.typed === "" && (root.due === "" || !root.compact)
                    leftPadding: 4
                    text: "New to-do"
                    font: line.font
                    color: Theme.fgDim
                }

                // the picked day; a click, Backspace or Esc takes it off again
                Item {
                    visible: root.writing && root.due !== ""
                    width: chip.width + 9
                    height: parent.height

                    Rectangle {
                        id: chip

                        x: 9
                        anchors.verticalCenter: parent.verticalCenter
                        width: chipRow.implicitWidth + 22
                        height: 34
                        radius: 17
                        color: Qt.alpha(Theme.accClock, chipMouse.containsMouse ? 0.28 : 0.16)

                        Row {
                            id: chipRow

                            anchors.centerIn: parent
                            height: parent.height
                            spacing: 7

                            Sym {
                                height: parent.height
                                text: "\u{F00ED}"
                                font.pixelSize: 16
                                color: Theme.accClock
                            }

                            Mono {
                                height: parent.height
                                text: root.due ? root.dayLabel(new Date(`${root.due}T12:00`)) : ""
                                font.pixelSize: root.m.mono
                                font.weight: Font.DemiBold
                                color: Theme.accClock
                            }

                            Sym {
                                height: parent.height
                                text: "\u{F0156}"
                                font.pixelSize: 14
                                color: Theme.accClock
                            }
                        }

                        MouseArea {
                            id: chipMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.due = ""
                        }
                    }
                }
            }
        }

        Rectangle {
            id: divider

            x: strip.x - 15
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 44
            color: Qt.alpha(Base16.base05, 0.14)
        }

        // the active segment stretches into an accent pill with its label
        Item {
            id: strip

            readonly property int index: root.segments.findIndex(s => s.id === root.segment)
            readonly property real activeWidth: 14 + 22 + 8 + Math.ceil(activeLabel.advanceWidth) + 18

            anchors {
                right: parent.right
                rightMargin: 12
                verticalCenter: parent.verticalCenter
            }
            width: 2 * 48 + activeWidth
            height: 44

            TextMetrics {
                id: activeLabel

                font.family: "NotoSans Nerd Font"
                font.pixelSize: 16
                font.weight: Font.DemiBold
                text: root.segments[strip.index].label
            }

            Rectangle {
                x: strip.index * 48
                width: strip.activeWidth
                height: 44
                radius: 22
                color: Theme.accClock

                Behavior on x {
                    SpringAnimation { spring: 4; damping: 0.4; epsilon: 0.25 }
                }

                Behavior on width {
                    SpringAnimation { spring: 4; damping: 0.4; epsilon: 0.25 }
                }
            }

            Row {
                spacing: 4

                Repeater {
                    model: root.segments

                    delegate: Item {
                        id: segmentKey

                        required property var modelData
                        readonly property bool active: root.segment === modelData.id
                        readonly property color ink: active ? Theme.onAccent : segmentMouse.containsMouse ? Theme.fg : Base16.subtext0

                        width: active ? strip.activeWidth : 44
                        height: 44

                        Behavior on width {
                            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutQuint }
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: 8

                            Sym {
                                anchors.verticalCenter: parent.verticalCenter
                                text: segmentKey.modelData.glyph
                                font.pixelSize: 22
                                color: segmentKey.ink
                            }

                            Label {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: segmentKey.active
                                text: segmentKey.modelData.label
                                font.pixelSize: 16
                                font.weight: Font.DemiBold
                                color: segmentKey.ink
                            }
                        }

                        MouseArea {
                            id: segmentMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.show(segmentKey.modelData.id)
                        }
                    }
                }
            }
        }
    }
}
