import Quickshell
import qs.bar
import qs.launcher
import qs.notifications
import qs.osd
import qs.power
import qs.styles
import qs.switcher

ShellRoot {
    Launcher {
        id: launcherScope
    }

    NotificationCenter {}
    Osd {}
    PowerMenu {}

    Switcher {
        id: switcherScope
    }

    StyleMachine {
        launcher: launcherScope
        switcher: switcherScope
    }

    Variants {
        model: Quickshell.screens

        Bar {
            required property ShellScreen modelData

            screen: modelData
        }
    }
}
