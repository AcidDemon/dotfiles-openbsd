import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.bar

PanelWindow {
    id: root

    readonly property int closeDuration: host.closeDuration

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "qs-notifications"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    BackgroundEffect.blurRegion: host.blurRegion

    onScreenChanged: settle.restart()
    Component.onDestruction: Notifs.panelScreen = ""

    // a new window names the first screen until the compositor has placed it
    Timer {
        id: settle

        interval: 120
        running: true
        onTriggered: Notifs.panelScreen = root.screen?.name ?? ""
    }

    CenterHost {
        id: host

        anchors.fill: parent
        devicePixelRatio: root.devicePixelRatio
        screen: root.screen
    }
}
