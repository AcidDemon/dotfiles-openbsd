import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.theme

// The window every bar style shares. A style is an Item in styles/ with `required property var host`,
// `mask` (the Region that takes clicks) and `blurRegion`. Optional: `cardRadius`, `cardGap`,
// `cardColor`, `cardStem` and `cardSheets` for its hover cards, and `flush` for a window that starts at the screen's edges.
// Windows make way for Theme.railHeight; below that is room for a shadow.
PanelWindow {
    id: bar

    readonly property alias card: hoverCard
    // the laptop panel
    readonly property bool compact: width < 3000
    readonly property bool flush: style.item?.flush ?? false
    // windows make way for the same height either way
    readonly property real overhang: flush ? Theme.railMarginTop : 0

    function load(name) {
        style.setSource(Qt.resolvedUrl(`styles/${name}.qml`), { host: bar });
    }

    anchors {
        top: true
        left: true
        right: true
    }
    margins {
        top: Theme.railMarginTop - overhang
        left: flush ? 0 : Theme.railMarginSide
        right: flush ? 0 : Theme.railMarginSide
    }
    implicitHeight: Theme.railHeight + 14 + overhang
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: Theme.railHeight + overhang
    mask: style.item?.mask ?? null
    color: "transparent"
    WlrLayershell.namespace: "qs-bar"
    BackgroundEffect.blurRegion: style.item?.blurRegion ?? null

    Component.onCompleted: load(BarStyle.file)

    Connections {
        target: BarStyle

        function onFileChanged() {
            bar.load(BarStyle.file);
        }
    }

    IdleInhibitor {
        window: bar
        enabled: Sys.idleInhibited
    }

    HoverCard {
        id: hoverCard

        screen: bar.screen
        radius: style.item?.cardRadius ?? 12
        cut: style.item?.cardCut ?? 0
        cuts: style.item?.cardCuts ?? [true, true, true, true]
        gap: style.item?.cardGap ?? 6
        fill: style.item?.cardColor ?? Theme.cardBg
        stemmed: style.item?.cardStem ?? false
        sheets: style.item?.cardSheets ?? null
    }

    Loader {
        id: style

        anchors.fill: parent
        onStatusChanged: if (status === Loader.Error && !source.toString().endsWith("/Classic.qml")) bar.load("Classic")
    }
}
