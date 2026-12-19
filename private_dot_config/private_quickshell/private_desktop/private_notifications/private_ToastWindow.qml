import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.bar

// The popups' window. A style is an Item in styles/<Name>Toasts.qml that repeats over Notifs.popups,
// uses ToastLife for the countdown and offers `maskItem`, the item that takes clicks. Optional:
// `maskExtra` (a second one), `windowWidth`, `centered` (top centre, not the right edge), `overBar` (may cover the bar), `blurRegion`.
PanelWindow {
    id: root

    function load(name) {
        style.setSource(Qt.resolvedUrl(`styles/${name}Toasts.qml`), { host: root });
    }

    anchors {
        top: true
        right: !(style.item?.centered ?? false)
        bottom: true
    }
    implicitWidth: style.item?.windowWidth ?? 470
    exclusionMode: style.item?.overBar ? ExclusionMode.Ignore : ExclusionMode.Normal
    color: "transparent"
    mask: Region {
        item: style.item?.maskItem ?? null

        Region {
            item: style.item?.maskExtra ?? null
        }
    }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "qs-toasts"
    BackgroundEffect.blurRegion: style.item?.blurRegion ?? null

    Component.onCompleted: load(Notifs.styles[Notifs.style] ?? "Classic")

    Loader {
        id: style

        anchors.fill: parent
        onStatusChanged: if (status === Loader.Error && !source.toString().endsWith("/ClassicToasts.qml")) root.load("Classic")
    }
}
