import QtQuick
import Quickshell
import Quickshell.Io

// sleep+idle inhibitor: blocks suspend and every hypridle listener while held
QtObject {
    property string label: "Always-on"
    property string subtitle: ""
    property string glyph: String.fromCodePoint(0xF0176) // nf-md-coffee: monochrome, unlike the ☕ emoji
    property string mnemonic: "K"
    property bool active: inhibitor.running
    property bool closesPanel: false

    function activate() {
        inhibitor.running = !inhibitor.running;
    }

    property Process inhibitor: Process {
        command: [
            "systemd-inhibit",
            "--what=idle:sleep",
            "--who=Always-on",
            "--why=Keep always on (omni-shell tile)",
            "sleep", "infinity"
        ]
    }
}