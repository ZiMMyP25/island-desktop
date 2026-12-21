import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    property color accent: "#7aa2f7"
    signal dismissed
    property int selected: 2
    property int holding: -1
    property real progress: 0
    readonly property var names: ["Suspend", "Log Out", "Lock", "Reboot", "Shut Down"]
    readonly property var commands: [["omarchy-system", "suspend"], ["omarchy-system", "logout"], ["omarchy-system-lock"], ["omarchy-system", "reboot"], ["omarchy-system", "shutdown"]]
    focus: true
    function cancel() {
        countdown.stop();
        holding = -1;
        progress = 0;
    }
    function start(i) {
        if (holding !== -1)
            return;
        selected = i;
        holding = i;
        countdown.restart();
    }
    onVisibleChanged: {
        cancel();
        selected = 2;
        if (visible)
            uptime.running = true;
    }
    onActiveFocusChanged: if (!activeFocus)
        cancel()
    NumberAnimation {
        id: countdown
        target: root
        property: "progress"
        from: 0
        to: 1
        duration: 1350
        onFinished: {
            const i = root.holding;
            root.cancel();
            if (i < 0 || !root.visible || !root.enabled)
                return;
            root.dismissed();
            Quickshell.execDetached(root.commands[i]);
        }
    }
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Escape) {
            cancel();
            dismissed();
        } else if (e.key === Qt.Key_Left || e.key === Qt.Key_Right) {
            cancel();
            selected = (selected + (e.key === Qt.Key_Left ? 4 : 1)) % 5;
        } else if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(e.key)) {
            if (!e.isAutoRepeat)
                start(selected);
        } else
            return;
        e.accepted = true;
    }
    Keys.onReleased: e => {
        if (!e.isAutoRepeat && [Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(e.key))
            cancel();
    }
    Process {
        id: uptime
        command: ["cat", "/proc/uptime"]
        Component.onCompleted: if (root.visible)
            running = true
        stdout: StdioCollector {
            onStreamFinished: {
                const t = Math.floor(parseFloat(text) / 60);
                up.text = "Up " + (t >= 1440 ? Math.floor(t / 1440) + " d " : "") + Math.floor(t / 60) % 24 + " h " + t % 60 + " min";
            }
        }
    }
    Timer {
        running: root.visible
        interval: 60000
        repeat: true
        onTriggered: uptime.running = true
    }
    component Label: Text {
        anchors.horizontalCenter: parent.horizontalCenter
        font.family: "SF Pro Text, SF Compact Display, SF Pro Display"
        font.pixelSize: 11
        font.weight: Font.Medium
        color: "#838ba3"
    }
    Label {
        id: up
        y: 23
    }
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 58
        spacing: 21
        Repeater {
            model: 5
            Rectangle {
                id: button
                required property int index
                readonly property bool active: root.selected === index
                readonly property bool pressed: root.holding === index
                width: 41
                height: 41
                radius: 21
                color: pressed ? "#36191e" : active ? root.accent : "#1b1d21"
                Behavior on color {
                    ColorAnimation {
                        duration: 110
                    }
                }
                Canvas {
                    id: symbol
                    anchors.centerIn: parent
                    width: 52
                    height: 52
                    property color ink: button.pressed ? "#ff7588" : button.active ? "black" : "#cdd6f4"
                    property real fraction: button.pressed ? root.progress : 0
                    onInkChanged: requestPaint()
                    onFractionChanged: requestPaint()
                    onPaint: {
                        const c = getContext("2d"), pi = Math.PI;
                        c.reset();
                        c.translate(26, 26);
                        c.lineWidth = 1.45;
                        c.lineCap = "round";
                        c.lineJoin = "round";
                        c.strokeStyle = ink;
                        c.beginPath();
                        switch (button.index) {
                        case 0:
                            c.arc(0, 0, 6, 0.18, 4.53);
                            c.arc(4, -4, 5.5, 2.95, 1.76, true);
                            c.closePath();
                            break;
                        case 1:
                            c.moveTo(-1, -6);
                            c.lineTo(-6, -6);
                            c.lineTo(-6, 6);
                            c.lineTo(-1, 6);
                            c.moveTo(-1, 0);
                            c.lineTo(6, 0);
                            c.moveTo(3, -3);
                            c.lineTo(6, 0);
                            c.lineTo(3, 3);
                            break;
                        case 2:
                            c.arc(0, -2, 3.6, pi, 2 * pi);
                            c.rect(-5, -2, 10, 9);
                            c.moveTo(0, 2);
                            c.lineTo(0, 3);
                            break;
                        case 3:
                            c.arc(0, 0, 5.5, 0, 5.47);
                            c.moveTo(4, -7);
                            c.lineTo(4, -4);
                            c.lineTo(1, -4);
                            break;
                        case 4:
                            c.arc(0, 0, 6, -0.93, pi + 0.93);
                            c.moveTo(0, -7);
                            c.lineTo(0, -1);
                        }
                        c.stroke();
                        if (fraction > 0) {
                            c.beginPath();
                            c.lineWidth = 2;
                            c.arc(0, 0, 24, -pi / 2, 2 * pi * fraction - pi / 2);
                            c.stroke();
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: if (root.holding < 0)
                        root.selected = button.index
                    onPressed: root.start(button.index)
                    onExited: if (button.pressed)
                        root.cancel()
                    onCanceled: root.cancel()
                    onReleased: root.cancel()
                }
            }
        }
    }
    Label {
        y: root.holding < 0 ? 112 : 108
        color: root.holding < 0 ? "#cdd6f4" : "#ff7588"
        text: root.names[root.selected]
        font.weight: Font.DemiBold
    }
    Label {
        visible: root.holding >= 0
        y: 122
        color: "#db6479"
        font.pixelSize: 10
        text: "Keep holding to " + root.names[root.selected].toLowerCase()
    }
}
