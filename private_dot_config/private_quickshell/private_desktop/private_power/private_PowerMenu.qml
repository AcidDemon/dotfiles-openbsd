import QtQuick
import Quickshell
import Quickshell.Io
import qs.bar
import qs.theme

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
            id: windows

            model: Quickshell.screens
            delegate: {
                const style = Qt.createComponent(Qt.resolvedUrl(`${SessionStyle.powerFile}.qml`), Component.PreferSynchronous, windows);
                return style.status === Component.Ready ? style : classic;
            }

            property Component classic: PowerWindow {}
        }
    }
}
