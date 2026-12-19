import QtQuick
import Quickshell
import qs.bar
import qs.theme

// sizes and materials shared by the board and its toasts, and the blur behind every glass surface
Item {
    id: look

    // 1 on the ultrawide
    property real k: 1
    readonly property color ink: Theme.light ? Base16.base05 : Base16.base06
    readonly property color soft: Theme.light ? Base16.subtext1 : Base16.subtext0
    // nothing dims the desktop behind, so the glass has to carry text over snow without help
    readonly property color glass: Theme.light ? Qt.alpha(Base16.base00, 0.86) : Qt.alpha(Base16.mantle, 0.86)
    readonly property color deep: Theme.light ? Qt.alpha(Theme.crust, 0.9) : Qt.alpha(Theme.crust, 0.88)
    readonly property color line: Qt.alpha(Theme.fg, 0.12)
    readonly property color onCritical: Theme.light ? Theme.onAccent : Theme.crust
    property var glasses: []
    // what the glass that scrolls is clipped to
    property Item viewport: null
    readonly property Region blur: Region {
        regions: [...look.glasses.filter(g => !g.scrolls).map(g => g.region), scrolled, pulse]
    }
    property int settling: 0

    // empty glass was clicked
    signal bare

    // text never gets smaller than 13
    function px(size) {
        return Math.max(13, Math.round(size * k));
    }

    // a length that stays on whole pixels at the laptop's 1.25, where native text would lose columns
    function whole(size) {
        return Math.round(size * k / 4) * 4;
    }

    // a named icon arrives as an image too; only a real picture is worth a place of its own
    function pictureOf(n) {
        const image = Notifs.imageOf(n);
        return image.startsWith("image://icon/") ? "" : image;
    }

    function iconOf(n) {
        return Notifs.iconOf(n) || (pictureOf(n) ? "" : Notifs.imageOf(n));
    }

    // a Region does not notice its item's parents moving: measure again until the glide is over
    function settle() {
        settling = 5;
    }

    visible: false

    Region {
        id: scrolled

        item: look.viewport

        Region {
            intersection: Intersection.Intersect
            regions: look.glasses.filter(g => g.scrolls).map(g => g.region)
        }
    }

    Region {
        id: pulse

        x: look.settling
    }

    Timer {
        interval: 50
        repeat: true
        running: look.settling > 0
        onTriggered: look.settling -= 1
    }
}
