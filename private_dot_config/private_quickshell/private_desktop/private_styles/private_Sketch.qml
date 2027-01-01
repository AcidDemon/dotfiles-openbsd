import QtQuick
import "Reels.js" as Reels

// The picture of one style: all of the screen, or what of it fits a card. Read only while it is needed.
Item {
    id: root

    required property var host
    required property int part
    required property string style
    property bool needed: true
    property bool whole: false
    readonly property var picture: host.pictures[Reels.picture(part, style)] ?? null
    // a bar's picture is as wide as the screen and only as high as the bar
    readonly property size screen: Qt.size(host.width, part === 0 ? host.width * height / Math.max(1, width) : host.height)
    readonly property rect crop: {
        if (whole || part === 0 || !picture || height <= 0) return Qt.rect(0, 0, screen.width, screen.height);
        const c = Reels.crop(picture.box, screen.width, screen.height, width / height, part === 4);
        return Qt.rect(c.x, c.y, c.width, c.height);
    }
    readonly property real k: width / Math.max(1, crop.width)
    readonly property bool loading: image.status === Image.Loading

    onLoadingChanged: host.pending += loading ? 1 : -1
    Component.onDestruction: if (loading) host.pending -= 1

    Image {
        id: image

        // the part of the crop that is on the screen, in the picture's own pixels
        readonly property real fromX: Math.max(0, root.crop.x)
        readonly property real fromY: Math.max(0, root.crop.y)
        // never more than the file has: Qt would leave that as it is, and the clip would miss
        readonly property real dense: Math.min(root.k * root.host.devicePixelRatio, Math.min(1, Reels.pictureWidth / root.screen.width))

        x: (fromX - root.crop.x) * root.k
        y: (fromY - root.crop.y) * root.k
        width: Math.min(root.screen.width - fromX, root.crop.width) * root.k
        height: Math.min(root.screen.height - fromY, root.crop.height) * root.k
        source: root.needed && root.host.loaded ? root.picture?.source ?? "" : ""
        // a bar is so low that rounding its height would make it narrower
        sourceSize: Qt.size(Math.round(root.screen.width * dense), root.part === 0 ? 0 : Math.round(root.screen.height * dense))
        sourceClipRect: Qt.rect(Math.round(fromX * dense), Math.round(fromY * dense), Math.round(width / root.k * dense), Math.round(height / root.k * dense))
        asynchronous: true
        retainWhileLoading: true
    }
}
