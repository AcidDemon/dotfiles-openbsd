import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.theme

PanelWindow {
    id: root

    property Item target: null
    property Item pending: null
    property bool wanted: false
    // a card in use, as the mixer: it stays without the pointer and other cells leave it be; Esc or a click beside
    // it closes it
    property bool held: false
    property bool glide: false
    property real radius: 12
    // corners cut off instead of rounded, as long as the cut; `cuts` picks them: top left, top right, bottom right,
    // bottom left
    property real cut: 0
    property var cuts: [true, true, true, true]
    readonly property bool cutting: cut > 0 && !joined
    // to the bar
    property real gap: 6
    property color fill: Theme.cardBg
    // the card hangs from the bar; a cell can say with `hang` where, if not from its middle
    property bool stemmed: false
    readonly property real drop: stemmed ? gap + 12 : 0
    // the bar's sheets, if the card flows out of them
    property var sheets: null
    readonly property bool joined: sheets !== null
    // not narrower than the cell it flows out of
    property real cellWidth: 0
    // cells with `holdsCard` have a card to use: it takes the pointer and stays while that is on it
    readonly property bool usable: wanted && (target?.holdsCard ?? false)
    readonly property Component panel: target?.panel ?? null
    readonly property real boxWidth: Math.max(content.implicitWidth + 2, joined ? cellWidth : 0)
    readonly property real boxHeight: content.implicitHeight + 2

    function close() {
        closeTimer.stop();
        wanted = false;
        glide = false;
        hideTimer.restart();
    }

    function enter(cell) {
        // `busy` is a cell with a menu open
        if (!cell.tip && !cell.panel || target?.busy || held) return;
        closeTimer.stop();
        if (wanted) {
            target = cell;
            content.flash();
        } else {
            pending = cell;
            openTimer.restart();
        }
    }

    function leave(cell) {
        if (pending === cell) {
            openTimer.stop();
            pending = null;
        }
        if (target === cell) closeTimer.restart();
    }

    function place() {
        if (!target) return;
        // this surface has no real width until the compositor configures it
        const bar = target.QsWindow.window;
        // a cell going with its bar style leaves the window before it is gone
        if (!bar) return;
        // the bar's window can start further out than this one
        const side = margins.left - bar.margins.left;
        const foot = target.mapToItem(null, target.hang ?? target.width / 2, target.height);
        cellWidth = target.mapToItem(null, target.width, 0).x - target.mapToItem(null, 0, 0).x;
        sheet.foot = foot.x;
        // a sheet in use stays under the pointer when the bar's grows, as for a microphone it muted
        const spot = `${foot.x} ${boxWidth}`;
        if (joined && spot !== sheet.spot) box.targetX = sheet.place;
        else if (!joined) box.targetX = Math.max(0, Math.min(foot.x - side - boxWidth / 2, bar.width - 2 * side - boxWidth));
        sheet.spot = spot;
        stem.targetX = foot.x - side;
        stem.y = foot.y + bar.margins.top - margins.top;
    }

    onTargetChanged: if (!target && wanted) closeTimer.restart()
    // a cell can take its card back, as a track cell does while a notification shows in its place
    onPanelChanged: if (wanted && !panel && !target?.tip) close()

    anchors {
        top: true
        bottom: root.held
        left: true
        right: true
    }
    margins {
        top: Theme.railMarginTop + Theme.railHeight + gap - drop
        left: joined ? 0 : Theme.railMarginSide
        right: joined ? 0 : Theme.railMarginSide
    }
    exclusionMode: ExclusionMode.Ignore
    implicitHeight: drop + Math.max(box.height, boxHeight) + (joined ? 50 : 8)
    color: "transparent"
    visible: false
    mask: Region {
        item: root.held && root.wanted ? catcher : root.usable ? reach : null
    }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "qs-bar-card"
    WlrLayershell.keyboardFocus: held && wanted ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Timer {
        id: openTimer

        interval: 120
        onTriggered: {
            // gone with its tray icon or bar style
            if (!root.pending) return;
            root.target = root.pending;
            root.pending = null;
            root.glide = false;
            root.visible = true;
            sheet.spot = "";
            root.place();
            root.wanted = true;
            Qt.callLater(() => root.glide = true);
        }
    }

    Timer {
        id: closeTimer

        interval: 120
        onTriggered: if (!root.held || !root.target) root.close()
    }

    Timer {
        id: hideTimer

        interval: Theme.animFast
        onTriggered: {
            if (root.wanted) return;
            root.visible = false;
            // only now, so the mixer fades out as itself and not as the dials
            root.held = false;
            // unloads the panel, so a hidden card does no work (a history card redraws on every sample); a cell
            // with a menu open keeps it, the menu lives in its panel
            if (!root.target?.busy) root.target = null;
        }
    }

    Timer {
        interval: 50
        repeat: true
        running: root.visible
        onTriggered: root.place()
    }

    HoverHandler {
        onHoveredChanged: {
            if (hovered) closeTimer.stop();
            else closeTimer.restart();
        }
    }

    // held, the window reaches down the screen: a click beside the card closes it, and Esc
    MouseArea {
        id: catcher

        anchors.fill: parent
        enabled: root.held
        focus: true
        acceptedButtons: Qt.AllButtons
        onClicked: mouse => {
            if (!box.contains(mapToItem(box, mouse.x, mouse.y))) root.close();
        }
        Keys.onEscapePressed: root.close()
    }

    // up to the cell, so the pointer can cross the gap
    Item {
        id: reach

        x: box.x
        y: stem.y
        width: box.width
        height: box.y + box.height - y
    }

    HangingSheet {
        id: sheet

        property string spot: ""

        visible: root.joined
        x: box.x
        y: box.y
        width: box.width
        height: box.height
        opacity: box.opacity
        color: root.fill
        sheets: root.sheets ?? []
        target: root.boxWidth
        goal: box.targetX
        room: root.target?.QsWindow.window?.width ?? 0
    }

    Rectangle {
        id: box

        property real targetX: 0

        x: targetX
        y: root.drop + (root.wanted ? 0 : -6)
        width: root.boxWidth
        height: root.boxHeight
        opacity: root.wanted ? 1 : 0
        color: root.joined || root.cutting ? "transparent" : root.fill
        radius: root.cutting ? 0 : root.radius
        border {
            width: root.joined || root.cutting ? 0 : 1
            color: Theme.cardBorder
        }
        clip: true

        Shape {
            id: edge

            readonly property real w: box.width
            readonly property real h: box.height
            readonly property real c: Math.min(root.cut, w / 2, h / 2)
            readonly property real tl: root.cuts[0] ? c : 0
            readonly property real tr: root.cuts[1] ? c : 0
            readonly property real br: root.cuts[2] ? c : 0
            readonly property real bl: root.cuts[3] ? c : 0

            visible: root.cutting
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: root.fill
                strokeColor: Theme.cardBorder
                strokeWidth: 1
                joinStyle: ShapePath.MiterJoin
                startX: 0.5 + edge.tl
                startY: 0.5

                PathLine { x: edge.w - 0.5 - edge.tr; y: 0.5 }
                PathLine { x: edge.w - 0.5; y: 0.5 + edge.tr }
                PathLine { x: edge.w - 0.5; y: edge.h - 0.5 - edge.br }
                PathLine { x: edge.w - 0.5 - edge.br; y: edge.h - 0.5 }
                PathLine { x: 0.5 + edge.bl; y: edge.h - 0.5 }
                PathLine { x: 0.5; y: edge.h - 0.5 - edge.bl }
                PathLine { x: 0.5; y: 0.5 + edge.tl }
                PathLine { x: 0.5 + edge.tl; y: 0.5 }
            }
        }

        Behavior on x {
            enabled: root.glide
            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
        }

        Behavior on width {
            enabled: root.glide
            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
        }

        Behavior on height {
            enabled: root.glide
            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
        }

        Behavior on y {
            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
        }

        Behavior on opacity {
            NumberAnimation { duration: Theme.animFast }
        }

        Item {
            id: content

            function flash() {
                flashIn.restart();
            }

            x: (root.boxWidth - implicitWidth) / 2
            y: 1
            implicitWidth: root.panel ? panelLoader.implicitWidth : label.implicitWidth
            implicitHeight: root.panel ? panelLoader.implicitHeight : label.implicitHeight

            NumberAnimation on opacity {
                id: flashIn

                running: false
                from: 0
                to: 1
                duration: Theme.animNormal
            }

            Txt {
                id: label

                visible: !root.panel
                text: root.target?.tip ?? ""
                textFormat: Text.PlainText
                font.pixelSize: root.joined ? 16 : 14
                leftPadding: root.joined ? 24 : Math.max(10, root.radius * 0.65)
                rightPadding: leftPadding
                topPadding: root.joined ? 12 : Math.max(6, root.radius * 0.35)
                bottomPadding: topPadding
            }

            Loader {
                id: panelLoader

                active: root.panel !== null
                sourceComponent: root.panel
            }
        }
    }
    Stem {
        id: stem

        property real targetX: 0

        visible: root.stemmed
        x: targetX - width / 2
        height: root.drop - y
        opacity: box.opacity

        Behavior on x {
            enabled: root.glide
            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
        }
    }
}
