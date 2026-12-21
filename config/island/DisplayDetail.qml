import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: ui
    property color accent: "#96e0d5"
    property string monitorName: ""
    property var screens: []
    property int index: 0
    readonly property var display: screens[index] || null
    readonly property string name: display?.name ?? ""
    readonly property string original: display ? display.width + "x" + display.height : ""
    readonly property var modes: (display?.availableModes ?? []).filter(m => /^[0-9]+x[0-9]+@[0-9.]+Hz$/.test(m))
    readonly property var sizes: [...new Set(modes.map(m => m.split("@")[0]))]
    readonly property var rates: modes.filter(m => m.startsWith(size + "@")).map(m => parseFloat(m.split("@")[1])).sort((a, b) => b - a)
    property string size: ""
    property real rate: 0
    property real scaling: 1
    property string message: ""
    property int remaining: 0
    readonly property bool busy: remaining > 0 || action.running
    readonly property bool edited: !!display && (size !== original || Math.abs(rate - display.refreshRate) > .011 || Math.abs(scaling - display.scale) > .001)
    readonly property var factors: {
        let [w, h] = size.split("x").map(Number);
        return [1, 1.25, 1.5, 1.6, 1.75, 2, 2.5, 3, 4].filter(s => w / s >= 640 && h / s >= 480 && w * 120 % (s * 120) === 0 && h * 120 % (s * 120) === 0);
    }
    function read() {
        if (!query.running)
            query.running = true;
    }
    function select(i) {
        index = i;
        if (!display)
            return;
        size = original;
        rate = Number(display.refreshRate.toFixed(2));
        scaling = display.scale;
    }
    function cycle(items, val, step) {
        if (!items.length)
            return val;
        return items[(items.indexOf(val) + step + items.length) % items.length];
    }
    Component.onCompleted: read()
    Process {
        id: query
        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let prefer = ui.name || ui.monitorName;
                    ui.screens = JSON.parse(text).filter(d => !d.disabled);
                    let i = ui.screens.findIndex(d => d.name === prefer);
                    ui.select(i >= 0 ? i : Math.max(0, ui.screens.findIndex(d => d.focused)));
                } catch (e) {
                    ui.message = "Unable to read active displays";
                }
            }
        }
    }
    Brightness {
        id: brightness
        monitorName: ui.name
    }
    // The independent timer can restore the previous mode after this panel closes.
    readonly property string rollback: "island-display-revert"
    function run(kind, args) {
        if (action.running)
            return;
        message = "";
        action.kind = kind;
        action.command = args;
        action.running = true;
    }
    function preview() {
        if (busy || !edited || !rates.includes(rate) || !/^[A-Za-z0-9._-]+$/.test(name))
            return;
        let previous = original + "@" + Number(display.refreshRate.toFixed(2));
        const program = `
set -eu
unit=$1
port=$2
old=$3
scale=$4
new=$5
factor=$6
systemd-run --user --setenv=PATH="$PATH" --setenv=OMARCHY_PATH="$OMARCHY_PATH" --setenv=HYPRLAND_INSTANCE_SIGNATURE="$HYPRLAND_INSTANCE_SIGNATURE" --quiet --collect --unit="$unit" --on-active=18s --timer-property=AccuracySec=100ms /usr/bin/bash -c 'omarchy-hyprland-monitor-resolution --monitor "$1" "$2" && omarchy-hyprland-monitor-scaling --monitor "$1" "$3"' bash "$port" "$old" "$scale"
if [[ $new != "$old" ]]; then omarchy-hyprland-monitor-resolution --monitor "$port" "$new"; fi
omarchy-hyprland-monitor-scaling --monitor "$port" "$factor"
`;

        run("apply", ["bash", "-c", program, "bash", rollback, name, previous, String(display.scale), size + "@" + rate, String(scaling)]);
    }
    function confirm() {
        if (remaining < 2)
            return;
        run("keep", ["systemctl", "--user", "stop", rollback + ".timer"]);
    }
    function revert() {
        run("restore", ["bash", "-c", 'systemctl --user start "$1.service" && systemctl --user stop "$1.timer"', "bash", rollback]);
    }
    Process {
        id: action
        property string kind
        onExited: code => {
            if (code !== 0) {
                ui.message = "Unable to " + kind + " display settings";
                ui.read();
            } else if (kind === "apply")
                ui.remaining = 16;
            else {
                ui.remaining = 0;
                ui.read();
            }
        }
    }
    Timer {
        running: ui.remaining > 0
        interval: 1000
        repeat: true
        onTriggered: {
            if (--ui.remaining === 0)
                ui.revert();
        }
    }
    component Txt: Text {
        color: "#cdd6f4"
        font.family: "SF Pro Text"
        font.pixelSize: 14
        textFormat: Text.PlainText
        elide: Text.ElideRight
        anchors.verticalCenter: parent.verticalCenter
    }
    component Button: Rectangle {
        property string title
        property bool primary: false
        signal clicked
        color: primary ? ui.accent : hit.containsMouse ? "#303039" : "#202027"
        Behavior on color { ColorAnimation { duration: 100; easing.type: Easing.OutCubic } }
        radius: height / 2
        opacity: enabled ? 1 : .45
        Txt {
            anchors.horizontalCenter: parent.horizontalCenter
            text: parent.title
            font.weight: Font.DemiBold
            color: parent.primary ? "#111317" : "#cdd6f4"
        }
        MouseArea {
            id: hit
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.clicked()
        }
    }
    component Picker: Rectangle {
        property string title
        property string value
        signal step(int delta)
        width: ui.width
        height: 64
        radius: 24
        color: "#0e0e11"
        Txt {
            x: 17
            text: parent.title
            color: "#85899c"
        }
        Txt {
            anchors.right: parent.right
            anchors.rightMargin: 100
            width: 210
            horizontalAlignment: Text.AlignRight
            text: parent.value
        }
        Button {
            x: parent.width - 88
            y: 15
            width: 34
            height: 34
            title: "‹"
            onClicked: parent.step(-1)
        }
        Button {
            x: parent.width - 46
            y: 15
            width: 34
            height: 34
            title: "›"
            onClicked: parent.step(1)
        }
        WheelHandler {
            onWheel: e => parent.step(e.angleDelta.y > 0 ? 1 : -1)
        }
    }
    Column {
        width: parent.width
        spacing: 11
        Picker {
            title: "Display"
            value: ui.name ? ui.display.model + " · " + ui.name : "Detecting…"
            enabled: !ui.busy && ui.screens.length > 1
            onStep: d => ui.select((ui.index + ui.screens.length + d) % ui.screens.length)
        }
        Rectangle {
            width: parent.width
            height: 78
            radius: 24
            color: "#0e0e11"
            Txt {
                x: 16
                anchors.verticalCenterOffset: -17
                text: "Brightness"
            }
            Txt {
                anchors.right: parent.right
                anchors.rightMargin: 16
                anchors.verticalCenterOffset: -17
                color: "#85899c"
                text: brightness.available ? Math.round(brightness.level * 100) + "%" : "—"
            }
            Rectangle {
                x: 14
                y: 40
                width: parent.width - 28
                height: 24
                radius: 12
                color: "#070709"
                Rectangle {
                    width: parent.width * brightness.level
                    Behavior on width { enabled: !levelDrag.pressed; NumberAnimation { duration: 115; easing.type: Easing.OutCubic } }
                    height: 24
                    radius: 12
                    color: ui.accent
                    visible: brightness.available
                }
                MouseArea {
                    id: levelDrag
                    anchors.fill: parent
                    enabled: brightness.available
                    onPressed: e => brightness.setLevel(e.x / width)
                    onPositionChanged: e => {
                        if (pressed)
                            brightness.setLevel(e.x / width);
                    }
                }
            }
        }
        Picker {
            title: "Resolution"
            value: ui.size.replace("x", " × ")
            enabled: !ui.busy && ui.sizes.length > 1
            onStep: d => {
                ui.size = ui.cycle(ui.sizes, ui.size, d);
                ui.rate = ui.rates[0] ?? 0;
                if (!ui.factors.includes(ui.scaling))
                    ui.scaling = 1;
            }
        }
        Picker {
            title: "Refresh rate"
            value: ui.rate + " Hz"
            enabled: !ui.busy && ui.rates.length > 1
            onStep: d => ui.rate = ui.cycle(ui.rates, ui.rate, d)
        }
        Picker {
            title: "Scale"
            value: Math.round(ui.scaling * 100) + "%"
            enabled: !ui.busy && ui.factors.length > 1
            onStep: d => ui.scaling = ui.cycle(ui.factors, ui.scaling, d)
        }
        Item {
            width: parent.width
            height: 28
            Txt {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                color: "#85899c"
                font.pixelSize: 13
                text: ui.remaining ? "Reverting in " + ui.remaining + " seconds" : ui.message || brightness.error || (ui.edited ? "Preview changes before keeping them" : "Choose a display to adjust its settings")
            }
        }
        Row {
            spacing: 12
            Button {
                width: (ui.width - 12) / 2
                height: 46
                title: ui.remaining ? "Revert" : "Reset"
                enabled: !action.running && (ui.edited || ui.remaining > 0)
                onClicked: ui.remaining ? ui.revert() : ui.select(ui.index)
            }
            Button {
                width: (ui.width - 12) / 2
                height: 46
                primary: true
                title: ui.remaining ? "Keep changes" : "Preview"
                enabled: !action.running && (ui.remaining ? ui.remaining > 1 : ui.edited)
                onClicked: ui.remaining ? ui.confirm() : ui.preview()
            }
        }
    }
}
