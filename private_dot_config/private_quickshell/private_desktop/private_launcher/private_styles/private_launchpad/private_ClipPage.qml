import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import qs.bar
import qs.theme
import "Layout.js" as Layout

// clipboard entries as a masonry of cards that each look like what they hold: images full-bleed, colours
// as swatches, code with line numbers, links by domain, commands after a prompt, and plain text
Item {
    id: page

    required property var host
    required property bool big
    property var items: []
    property bool active: true
    readonly property real s: big ? 1 : 0.78
    readonly property real colW: big ? 540 : 420
    readonly property real gap: 30 * s
    readonly property int cols: Math.max(1, Math.min(7, Math.floor((width + gap) / (colW + gap))))
    readonly property real band: cols * colW + (cols - 1) * gap
    readonly property string query: host.sources.query.trim()
    readonly property color ink: Theme.light ? Base16.base05 : Base16.base06
    readonly property var cards: items.map(item => Layout.clipCard(item, host.sources.clipTexts[item.key], colW, s))
    readonly property var byKey: {
        const out = {};
        for (const card of cards) out[card.key] = card;
        return out;
    }
    readonly property var masonry: Layout.masonry(cards, cols, colW, gap)
    property string selKey: ""
    readonly property var selected: masonry.places[selKey] ?? null
    readonly property bool empty: items.length === 0
    readonly property int pageSize: cols

    function follow() {
        if (active) selKey = host.currentItem?.key ?? "";
    }

    function key(event) {
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier)) return false;
        const dirs = {
            [Qt.Key_Left]: [-1, 0, 1],
            [Qt.Key_Right]: [1, 0, 1],
            [Qt.Key_Up]: [0, -1, 1e6],
            [Qt.Key_Down]: [0, 1, 1e6]
        };
        const dir = dirs[event.key];
        if (!dir || cards.length === 0) return false;
        const rects = cards.map(card => masonry.places[card.key]);
        const from = cards.findIndex(card => card.key === selKey);
        const to = from < 0 ? 0 : Layout.neighbour(rects, from, dir[0], dir[1], dir[2]);
        // Up and Down stay in their column; past its ends they step by rank like the host does
        if (to >= 0 && (dir[0] !== 0 || from < 0 || rects[to].x === rects[from].x)) host.select(to);
        else if (dir[1] !== 0) return false;
        return true;
    }

    // full images and texts only for what is on screen; short one-liners are already whole
    function decodeVisible() {
        if (!active) return;
        const top = flick.contentY - content.y - flick.height / 2;
        const bottom = top + flick.height * 2;
        for (const card of cards) {
            const place = masonry.places[card.key];
            const whole = card.kind === "colour" || card.kind === "link" || (card.item.title.length < 60 && !/[{};]|=>/.test(card.item.title));
            if (place.y + place.h >= top && place.y <= bottom && (card.kind === "image" || !whole)) host.sources.decode(card.item);
        }
    }

    Component.onCompleted: follow()
    onActiveChanged: {
        follow();
        Qt.callLater(decodeVisible);
    }
    onCardsChanged: Qt.callLater(decodeVisible)
    onSelectedChanged: reveal()
    onHeightChanged: reveal()

    // scrolls only as far as the selection needs, and back to the top when everything fits
    function reveal() {
        let y = flick.contentY;
        if (selected) {
            const top = content.y + selected.y - 20;
            const bottom = content.y + selected.y + selected.h + 20;
            if (top < y) y = top;
            else if (bottom > y + flick.height) y = bottom - flick.height;
        }
        flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, y));
    }

    Connections {
        target: page.host

        function onCurrentChanged() {
            page.follow();
        }
    }

    Flickable {
        id: flick

        anchors.fill: parent
        contentWidth: width
        contentHeight: Math.max(height, page.masonry.height + 40)
        interactive: page.masonry.height + 40 > height
        onContentHeightChanged: page.reveal()
        clip: interactive
        boundsBehavior: Flickable.StopAtBounds
        onContentYChanged: Qt.callLater(page.decodeVisible)

        Behavior on contentY {
            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
        }

        // a scrolling masonry takes the presses, so its empty space closes like the window's does
        MouseArea {
            width: flick.contentWidth
            height: flick.contentHeight
            onClicked: page.host.close()
        }

        Item {
            id: content

            x: (flick.width - page.band) / 2
            y: Math.max(20, (flick.height - page.masonry.height) / 2)
            width: page.band
            height: page.masonry.height

            // the selection ring sits outside the lifted card
            Rectangle {
                id: ring

                readonly property var at: page.selected

                x: (at?.x ?? 0) - 4
                y: (at?.y ?? 0) - 6 * page.s - 4
                width: (at?.w ?? 0) + 8
                height: (at?.h ?? 0) + 8
                radius: 22 * page.s + 4
                color: "transparent"
                border.width: 4
                border.color: Theme.accClock
                opacity: at ? 1 : 0

                Behavior on opacity {
                    NumberAnimation { duration: Theme.animFast }
                }

                Behavior on x {
                    enabled: ring.opacity > 0.99
                    NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                }

                Behavior on y {
                    enabled: ring.opacity > 0.99
                    NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                }

                Behavior on height {
                    enabled: ring.opacity > 0.99
                    NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                }
            }

            Repeater {
                model: ScriptModel {
                    values: page.cards
                    objectProp: "key"
                }

                delegate: Card {
                    view: page
                }
            }
        }
    }

    component Card: Item {
        id: card

        required property var modelData
        property var view
        readonly property var c: view.byKey[modelData.key] ?? modelData
        readonly property var place: view.masonry.places[modelData.key] ?? ({ x: 0, y: 0, w: view.colW, h: 0 })
        readonly property bool selected: view.selKey === modelData.key
        readonly property real s: view.s
        readonly property real pad: 22 * s
        property real intro: 0

        x: place.x
        y: place.y - (selected ? 6 * s : 0)
        width: place.w
        height: place.h
        z: selected ? 1 : 0
        opacity: intro
        scale: 0.94 + 0.06 * intro

        Behavior on y {
            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
        }

        SequentialAnimation on intro {
            PauseAnimation { duration: Math.abs(card.place.x + card.place.w / 2 - view.band / 2) / view.colW * 40 }
            NumberAnimation { to: 1; duration: 240; easing.type: Easing.OutCubic }
        }

        // the lifted card's shadow, cast by its bottom only so it falls below the card instead of darkening it
        RectangularShadow {
            y: Math.max(0, card.height - 44 * card.s)
            width: card.width
            height: Math.min(card.height, 44 * card.s)
            radius: 22 * card.s
            offset.y: 28 * card.s
            blur: 70 * card.s
            spread: -10 * card.s
            color: Qt.alpha(Theme.crust, 0.55)
            opacity: card.selected ? 1 : 0
            visible: opacity > 0

            Behavior on opacity {
                NumberAnimation { duration: Theme.animFast }
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: 22 * card.s
            color: card.c.kind === "code" || card.c.kind === "command" ? Qt.alpha(Theme.crust, 0.78) : Qt.alpha(Base16.base02, 0.62)
            border.width: 1
            border.color: Qt.alpha(Theme.fg, 0.09)
        }

        Loader {
            width: parent.width
            active: card.c.kind === "image" || card.c.kind === "colour"
            sourceComponent: card.c.kind === "image" ? picture : swatch
        }

        Component {
            id: picture

            ClippingRectangle {
                width: card.width
                height: card.c.pic
                topLeftRadius: 22 * card.s
                topRightRadius: 22 * card.s
                bottomLeftRadius: 0
                bottomRightRadius: 0
                color: Base16.base02

                Image {
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: view.colW
                    source: view.host.sources.clipImages[card.c.key] ?? ""
                }
            }
        }

        Component {
            id: swatch

            Rectangle {
                width: card.width
                height: 150 * card.s
                topLeftRadius: 22 * card.s
                topRightRadius: 22 * card.s
                color: card.c.text
            }
        }

        // the body sits between the top padding and the footer, as tall as Layout.clipCard measured it
        Item {
            x: card.pad
            y: card.c.kind === "colour" ? 150 * card.s + card.pad : card.pad
            width: card.width - 2 * card.pad
            height: card.height - y - 52 * card.s
            visible: card.c.kind !== "image"

            Txt {
                width: parent.width
                visible: card.c.kind === "text" || card.c.kind === "command" || card.c.kind === "colour"
                text: card.c.kind === "command"
                    ? `<font color="${Base16.base0B}"><b>$</b></font> ${Layout.mark(card.c.text, view.query, Theme.matchOnDark)}`
                    : Layout.mark(card.c.text, view.query, Theme.matchOnDark)
                textFormat: Text.StyledText
                wrapMode: card.c.kind === "command" ? Text.WrapAnywhere : Text.Wrap
                maximumLineCount: Math.max(1, Math.floor((parent.height + 2) / lineHeight))
                elide: Text.ElideRight
                verticalAlignment: Text.AlignTop
                lineHeightMode: Text.FixedHeight
                lineHeight: font.pixelSize * (card.c.kind === "command" ? 1.35 : 1.45)
                font.pixelSize: (card.c.kind === "command" ? 18 : card.c.kind === "colour" ? 28 : 22) * card.s
                font.weight: card.c.kind === "colour" ? Font.Light : Font.Normal
                color: card.c.kind === "command" ? Theme.fg : view.ink
            }

            Column {
                visible: card.c.kind === "link"

                Txt {
                    width: card.width - 2 * card.pad
                    height: 40 * card.s
                    text: Layout.mark(card.c.domain ?? "", view.query, Theme.matchOnDark)
                    textFormat: Text.StyledText
                    elide: Text.ElideRight
                    font.pixelSize: 30 * card.s
                    font.weight: Font.Light
                    color: view.ink
                }

                Item {
                    width: 1
                    height: 8 * card.s
                }

                Txt {
                    width: card.width - 2 * card.pad
                    visible: text !== ""
                    text: Layout.mark(card.c.path ?? "", view.query, Theme.matchOnDark)
                    textFormat: Text.StyledText
                    wrapMode: Text.WrapAnywhere
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignTop
                    font.pixelSize: 16 * card.s
                    font.weight: Font.Normal
                    color: Theme.accClock
                }
            }

            Column {
                visible: card.c.kind === "code"

                Repeater {
                    model: card.c.kind === "code" ? card.c.lines : []

                    delegate: Row {
                        id: line

                        required property string modelData
                        required property int index

                        height: 25.6 * card.s

                        Txt {
                            width: 30 * card.s
                            text: line.index + 1
                            font.pixelSize: 16 * card.s
                            font.weight: Font.Normal
                            color: Theme.overlay0
                        }

                        Txt {
                            width: card.width - 2 * card.pad - 30 * card.s
                            text: line.modelData
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font.pixelSize: 16 * card.s
                            font.weight: Font.Normal
                            color: Theme.fg
                        }
                    }
                }
            }
        }

        Item {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                leftMargin: card.pad
                rightMargin: card.pad
                bottomMargin: 16 * card.s
            }
            height: 22 * card.s

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10 * card.s

                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    text: ({ image: "\u{F02E9}", command: "\u{F018D}", link: "\u{F0337}", colour: "\u{F03D8}", code: "\u{F0169}", text: "\u{F09ED}" })[card.c.kind] ?? ""
                    size: 17 * card.s
                    color: card.selected ? Theme.fg : Theme.fgDim
                }

                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    text: card.c.kind === "image" ? card.c.meta : ({ command: "Command", link: "Link", colour: "Colour", code: "Code", text: "Text" })[card.c.kind] ?? ""
                    textFormat: Text.PlainText
                    font.pixelSize: 14 * card.s
                    font.weight: Font.Normal
                    color: card.selected ? Theme.fg : Theme.fgDim
                }
            }

            Txt {
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                text: {
                    switch (card.c.kind) {
                    case "image": return card.c.size;
                    case "code": return `${card.c.lines.length + card.c.more} lines`;
                    case "colour": {
                        const color = Qt.color(card.c.text);
                        return `rgb ${Math.round(color.r * 255)} ${Math.round(color.g * 255)} ${Math.round(color.b * 255)}`;
                    }
                    case "text": return `${card.c.text.length} chars`;
                    }
                    return "";
                }
                textFormat: Text.PlainText
                font.pixelSize: 14 * card.s
                font.weight: Font.Normal
                color: Theme.fgDim
            }
        }

        Rectangle {
            anchors {
                top: parent.top
                right: parent.right
                margins: 16 * card.s
            }
            visible: card.selected
            width: go.implicitWidth + 28 * card.s
            height: go.implicitHeight + 12 * card.s
            radius: 12 * card.s
            color: Theme.accClock

            Txt {
                id: go

                anchors.centerIn: parent
                text: "↵ copy"
                textFormat: Text.PlainText
                font.pixelSize: 15 * card.s
                font.weight: Font.Bold
                color: Theme.onAccent
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onPositionChanged: {
                const index = view.items.findIndex(item => item.key === card.modelData.key);
                if (index >= 0) view.host.select(index);
            }
            onClicked: view.host.run(card.c.item)
        }
    }
}
