import QtQuick

// A picture bent onto the inside of a ring that turns round an upright or a level axis, lit like the switcher's cards.
Item {
    id: root

    property string source: ""
    // the picture is drawn once at this size and only bent and scaled afterwards
    property real flatWidth: 0
    property real flatHeight: 0
    property bool upright: false
    // where the wallpaper lies in the picture
    property rect wallpaperArea: Qt.rect(0, 0, flatWidth, flatHeight)
    property real theta: 0
    // along the ring and across it, in units of the ring's radius
    property real arc: 0
    property real across: 0
    // how far above the middle of the ring the picture sits, in the same units
    property real rise: 0
    property real focal: 1
    property real back: 0
    property real centreX: 0
    property real centreY: 0
    property real floorY: 0
    property bool selected: false
    property var colors: ({})
    property real fade: 1
    property bool reachable: fade > 0.3
    property real gloss: 0
    property real edge: 0
    property real shadow: 0
    property real reflect: 0
    property real floorOpacity: 0
    property Item under: null
    // the name stands outside the bent picture, so it stays sharp at every size
    property string label: ""
    property string note: ""
    property real textSize: 15
    // the name is not dimmed with the picture, so it stays readable; it only goes as the picture leaves
    property real labelShown: fade
    // where on the picture the name stands, and which corner of the name sits there
    property point labelAt: Qt.point(0.5, 1)
    property point labelCorner: Qt.point(0.5, 1)
    default property alias content: picture.data

    // niri's border: the theme's active gradient, inactive-color for the rest
    readonly property color borderTop: selected ? colors.borderFrom : colors.base02
    readonly property color borderBottom: selected ? colors.borderTo : colors.base02
    // the border, at least two pixels wide
    readonly property real pad: Math.max(Math.min(arc, across) * 0.008, 2 * (1 + back) / focal)
    // the strip's own width and height; its shapes are measured in its height
    readonly property real stripW: upright ? across : arc
    readonly property real stripH: upright ? arc : across
    readonly property real corner: Math.min(arc, across) * 0.05
    readonly property vector4d rounding: Qt.vector4d(Math.min(flatWidth, flatHeight) * 0.05 / Math.max(1, flatHeight), 0, flatWidth / Math.max(1, flatHeight), 0)

    signal clicked
    signal wheel(var event)

    anchors.fill: parent

    function project(along, off) {
        const z = Math.cos(along) + back;
        const a = focal * Math.sin(along) / z, b = focal * (off + rise) / z;
        return upright ? Qt.point(centreX - b, centreY - a) : Qt.point(centreX - a, centreY - b);
    }

    // a point of the flat picture, from its top left, on the screen
    function point(u, v) {
        return upright ? project(theta + (0.5 - v) * arc, (0.5 - u) * across) : project(theta + (0.5 - u) * arc, (0.5 - v) * across);
    }

    component Strip: ShaderEffect {
        property vector4d flatRect: Qt.vector4d(0, 0, root.flatWidth, root.flatHeight)
        property vector4d view: Qt.vector4d(root.focal, root.centreX, root.centreY, root.back)
        property vector4d strip: Qt.vector4d(root.theta, root.arc, root.across, root.rise)
        property vector4d pose: Qt.vector4d(1, 1, 0, root.floorY)
        property vector4d light: Qt.vector4d(0, 0, 0, 0)
        property vector4d colorTop: Qt.vector4d(0, 0, 0, 0)
        property vector4d colorBottom: Qt.vector4d(0, 0, 0, 0)
        property vector4d box: Qt.vector4d(0, 0, 1, 0)
        property real upright: root.upright ? 1 : 0

        anchors.fill: parent
        vertexShader: Qt.resolvedUrl("shaders/ring.vert.qsb")
        // a segment every 16 pixels along the bend, so long edges stay smooth
        mesh: GridMesh {
            readonly property int segments: Math.max(48, Math.ceil((root.upright ? root.flatHeight : root.flatWidth) / 16))

            resolution: root.upright ? Qt.size(1, segments) : Qt.size(segments, 1)
        }
    }

    Item {
        id: picture

        width: root.flatWidth
        height: root.flatHeight
        visible: false

        Rectangle {
            anchors.fill: parent
            color: root.colors.crust
        }

        Image {
            x: root.wallpaperArea.x
            y: root.wallpaperArea.y
            width: root.wallpaperArea.width
            height: root.wallpaperArea.height
            source: root.source !== "" ? "file://" + root.source : ""
            // one size for every card, so they share one decoded picture
            sourceSize.width: 2048
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            retainWhileLoading: true
        }
    }

    ShaderEffectSource {
        id: texture

        width: picture.width
        height: picture.height
        sourceItem: picture
        mipmap: true
        smooth: true
        visible: false
    }

    Strip {
        property var source: texture

        parent: root.under ?? root
        visible: root.visible && opacity > 0.002 && !root.upright
        opacity: root.reflect * (1 - root.floorOpacity) * root.fade
        pose: Qt.vector4d(1, 1, 1, root.floorY)
        box: root.rounding
        fragmentShader: Qt.resolvedUrl("shaders/card.frag.qsb")
    }

    // soft shadow: a blurred core about the card's size, a little lower; the switcher's, measured in the card's shorter side
    Strip {
        readonly property real m: Math.min(root.arc, root.across)
        readonly property real w: root.stripW + 0.43 * m
        readonly property real h: root.stripH + 0.5 * m

        parent: root.under ?? root
        visible: root.visible && opacity > 0.002
        opacity: root.shadow * root.fade
        strip: root.upright
            ? Qt.vector4d(root.theta - 0.07 * m, root.arc + 0.5 * m, root.across + 0.43 * m, root.rise)
            : Qt.vector4d(root.theta, root.arc + 0.43 * m, root.across + 0.5 * m, root.rise - 0.07 * m)
        pose: Qt.vector4d(1, 1.05, 0, root.floorY)
        colorTop: Qt.vector4d(0, 0, 0, 1)
        colorBottom: Qt.vector4d(0, 0, 0, 1)
        box: Qt.vector4d(0.105 * m / h, 0.222 * m / h, w / Math.max(1e-6, h), 0.3 * m / h)
        fragmentShader: Qt.resolvedUrl("shaders/shape.frag.qsb")
    }

    Strip {
        readonly property real w: root.stripW + 2 * root.pad
        readonly property real h: root.stripH + 2 * root.pad
        readonly property real pixels: Math.max(1, h * root.focal / (1 + root.back))

        visible: opacity > 0
        opacity: root.fade
        strip: Qt.vector4d(root.theta, root.arc + 2 * root.pad, root.across + 2 * root.pad, root.rise)
        pose: Qt.vector4d(1, 1.002, 0, root.floorY)
        colorTop: Qt.vector4d(root.borderTop.r, root.borderTop.g, root.borderTop.b, 1)
        colorBottom: Qt.vector4d(root.borderBottom.r, root.borderBottom.g, root.borderBottom.b, 1)
        box: Qt.vector4d((root.corner + root.pad) / Math.max(1e-6, h), 0.5 / pixels, w / Math.max(1e-6, h), 0.5 / pixels)
        fragmentShader: Qt.resolvedUrl("shaders/shape.frag.qsb")
    }

    Strip {
        property var source: texture

        visible: opacity > 0
        opacity: root.fade
        light: Qt.vector4d(root.gloss, root.edge, 0, 0)
        box: root.rounding
        fragmentShader: Qt.resolvedUrl("shaders/card.frag.qsb")
    }

    MouseArea {
        readonly property point a: root.project(root.theta + root.arc / 2, root.across / 2)
        readonly property point b: root.project(root.theta - root.arc / 2, -root.across / 2)

        x: Math.min(a.x, b.x)
        y: Math.min(a.y, b.y)
        width: Math.abs(b.x - a.x)
        height: Math.abs(b.y - a.y)
        visible: root.reachable
        onClicked: root.clicked()
        onWheel: event => root.wheel(event)
    }

    Rectangle {
        readonly property point spot: root.point(root.labelAt.x, root.labelAt.y)

        x: spot.x - width * root.labelCorner.x
        y: spot.y - height * root.labelCorner.y
        width: names.implicitWidth + root.textSize * 1.4
        height: names.implicitHeight + root.textSize * 0.5
        radius: Math.min(height / 2, root.textSize)
        visible: root.label !== "" && opacity > 0.01
        opacity: root.labelShown
        color: Qt.alpha(root.colors.crust, 0.72)

        Column {
            id: names

            anchors.centerIn: parent

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.label
                color: root.colors.base05
                font.family: "Archivo"
                font.pixelSize: root.textSize
                font.variableAxes: ({ wght: 600 })
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: root.note !== ""
                text: root.note
                color: root.colors.base05
                font.family: "Archivo"
                font.pixelSize: root.textSize
                font.variableAxes: ({ wght: 500 })
            }
        }
    }
}
