import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.bar
import qs.theme

// The windows every power menu shares, one per screen. A style is an Item here with `required property var screen`;
// it sets Power.open to close and may offer `topMargin` to start further down.
Scope {
    id: root

    IpcHandler {
        target: "power"

        function toggle(): void {
            Power.open = !Power.open;
        }
    }

    LazyLoader {
        active: Power.open

        Variants {
            model: Quickshell.screens

            PanelWindow {
                id: window

                required property ShellScreen modelData

                screen: modelData
                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }
                margins.top: style.item?.topMargin ?? 0
                exclusionMode: ExclusionMode.Ignore
                color: "transparent"
                // keeps the blur rules both compositors already have for wlogout
                WlrLayershell.namespace: "logout_dialog"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

                Loader {
                    id: style

                    anchors.fill: parent
                    focus: true
                    Component.onCompleted: setSource(Qt.resolvedUrl(`${SessionStyle.powerFile}.qml`), { screen: window.modelData })
                    // a style that fails to load would leave an invisible window holding the keyboard
                    onStatusChanged: {
                        if (status !== Loader.Error) return;
                        if (source.toString().endsWith("/Classic.qml")) Power.open = false;
                        else setSource(Qt.resolvedUrl("Classic.qml"), { screen: window.modelData });
                    }
                }
            }
        }
    }
}
