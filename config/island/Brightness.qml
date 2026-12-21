import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root
    property string monitorName: ""
    property real level: 0
    property bool available: false
    property string error: ""
    property int queued: -1
    property string target: ""
    property bool writing: false
    property bool ready: false
    Component.onCompleted: {
        ready = true;
        refresh();
    }
    onMonitorNameChanged: {
        queued = -1;
        available = false;
        error = "";
        refresh();
    }
    function refresh() {
        if (!ready || !monitorName || job.running)
            return;
        target = monitorName;
        writing = queued >= 0;
        let args = ["timeout", "6", "omarchy-brightness-display", "--no-osd", "--monitor", target];
        if (writing)
            args.push(queued + "%");
        queued = -1;
        job.command = args;
        job.running = true;
    }
    function setLevel(fraction) {
        if (!available || !isFinite(fraction))
            return;
        queued = Math.max(1, Math.min(100, Math.round(fraction * 100)));
        level = queued / 100;
        debounce.restart();
    }
    Timer {
        id: debounce
        interval: 70
        onTriggered: root.refresh()
    }
    Timer {
        interval: 9000
        running: root.monitorName !== ""
        repeat: true
        onTriggered: root.refresh()
    }
    Process {
        id: job
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.target !== root.monitorName || root.writing || root.queued >= 0)
                    return;
                if (/^[0-9]+$/.test(text.trim())) {
                    root.level = Math.min(1, Number(text.trim()) / 100);
                    root.available = true;
                    root.error = "";
                } else {
                    root.available = false;
                    root.error = "Brightness unavailable · Check DDC/CI";
                }
            }
        }
        onExited: code => {
            if (root.target === root.monitorName && code !== 0)
                root.error = root.writing ? "Brightness change failed" : "Brightness unavailable · Check DDC/CI";
            if (root.target !== root.monitorName || root.queued >= 0 || root.writing)
                debounce.restart();
        }
    }
}
