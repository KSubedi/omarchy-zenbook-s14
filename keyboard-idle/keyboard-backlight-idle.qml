import QtQml
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Turn the keyboard backlight off after 10 seconds idle and restore it on
// activity. While idle, the level to restore is kept in $XDG_RUNTIME_DIR/
// keyboard-backlight-idle, so anything else that manages the backlight can
// tell an idle blank from the user switching it off.
ShellRoot {
    id: root

    property bool pending: false

    function syncBacklight() {
        if (brightness.running) {
            pending = true
            return
        }

        pending = false
        brightness.command = ["/bin/sh", "-eu", "-c", [
            'keyboard=/sys/class/leds/asus::kbd_backlight',
            'state="$XDG_RUNTIME_DIR/keyboard-backlight-idle"',
            'exec 9>>"$state.lock"',
            'flock 9',
            'if [ "$1" = idle ]; then',
            '    [ -e "$state" ] || cat "$keyboard/brightness" > "$state"',
            '    level=0',
            'else',
            '    [ -e "$state" ] || exit 0',
            '    level=$(cat "$state")',
            '    rm -f "$state"',
            'fi',
            '[ "$(cat "$keyboard/brightness")" = "$level" ] ||',
            '    brightnessctl -q -d asus::kbd_backlight set "$level"'
        ].join("\n"), "sync-keyboard-brightness", idle.isIdle ? "idle" : "active"]
        brightness.running = true
    }

    Component.onCompleted: syncBacklight()

    IdleMonitor {
        id: idle
        timeout: 10
        respectInhibitors: false
        onIsIdleChanged: root.syncBacklight()
    }

    Process {
        id: brightness
        stderr: StdioCollector {
            onStreamFinished: if (text.trim() !== "") console.warn(text.trim())
        }
        onExited: if (root.pending) root.syncBacklight()
    }
}
