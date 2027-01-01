import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    required property var launcher

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "qs-launcher"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    // blurred by niri and Hyprland behind the style's translucent parts
    BackgroundEffect.blurRegion: host.blurRegion

    LauncherHost {
        id: host

        anchors.fill: parent
        launcher: root.launcher
        screen: root.screen
    }
}
