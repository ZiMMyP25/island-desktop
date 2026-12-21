import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io

Item {
    id: root
    property color accent: "#93e0d4"
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool powered: !!adapter?.enabled
    property bool searched: false
    property string pending: ""
    property string confirm: ""
    property string notice: ""
    readonly property var rows: {
        if (!powered)
            return [];
        return adapter.devices.values.filter(d => !!d).map(d => ({
                    address: d.address,
                    label: d.name || d.deviceName || d.address,
                    connected: d.connected,
                    known: d.paired || d.trusted || d.bonded,
                    icon: d.icon || ""
                })).filter(d => d.connected || d.known || searched).sort((a, b) => Number(b.connected) - Number(a.connected) || Number(b.known) - Number(a.known) || a.label.localeCompare(b.label));
    }
    onPoweredChanged: {
        searched = false;
        confirm = "";
        notice = "";
        if (!powered)
            scan.running = false;
    }
    function run(verb, address) {
        if (action.running)
            return;
        pending = address || "power";
        notice = "";
        confirm = "";
        action.command = ["omarchy-bluetooth", verb].concat(address ? [address] : []);
        action.running = true;
    }
    Process {
        id: action
        onExited: code => {
            root.notice = code === 0 ? "" : "Couldn’t complete the request. Try again.";
            root.pending = "";
        }
    }
    Process {
        id: scan
        command: ["bluetoothctl", "--timeout", "15", "scan", "on"]
        property bool canceled: false
        onExited: code => {
            if (code !== 0 && !canceled && root.powered)
                root.notice = "Scan failed. Check Bluetooth and retry.";
        }
    }
    function findDevices() {
        notice = "";
        if (scan.running) {
            scan.canceled = true;
            scan.running = false;
        } else {
            searched = true;
            scan.canceled = false;
            scan.running = true;
        }
    }
    component Label: Text {
        textFormat: Text.PlainText
        font.family: "SF Pro Text"
        font.pixelSize: 14
        font.weight: Font.Medium
        color: "#cdd6f4"
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }
    component Card: Rectangle {
        radius: 24
        color: "#0e0e11"
        border.color: "#19191c"
    }
    component Button: Rectangle {
        id: button
        property alias text: label.text
        property color ink: root.accent
        signal clicked
        width: label.implicitWidth + 24
        height: 32
        radius: 16
        anchors.verticalCenter: parent.verticalCenter
        color: Qt.alpha(ink, hit.pressed ? .28 : hit.containsMouse ? .19 : .105)
        opacity: enabled ? 1 : .55
        Behavior on color {
            ColorAnimation {
                duration: 110
            }
        }
        Label {
            id: label
            anchors.centerIn: parent
            font.pixelSize: 13
            color: button.ink
        }
        MouseArea {
            id: hit
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            anchors.fill: parent
            onClicked: button.clicked()
        }
    }
    Card {
        width: parent.width
        height: 68
        Label {
            x: 16
            y: 12
            text: "Bluetooth"
            font.weight: Font.DemiBold
        }
        Label {
            x: 16
            y: 34
            width: parent.width - 192
            font.pixelSize: 12
            color: "#85899c"
            text: !root.adapter ? "No adapter" : root.pending === "power" ? "Updating…" : !root.powered ? "Off" : scan.running ? "Looking for devices…" : "On"
        }
        Button {
            visible: root.powered
            enabled: !action.running
            anchors.right: power.left
            anchors.rightMargin: 12
            text: scan.running ? "Stop scan" : "Scan"
            onClicked: root.findDevices()
        }
        Rectangle {
            id: power
            width: 48
            height: 28
            radius: 14
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            color: root.powered ? root.accent : "#303038"
            opacity: root.adapter && !action.running ? 1 : .55
            Behavior on color {
                ColorAnimation {
                    duration: 145
                }
            }
            Rectangle {
                x: root.powered ? 23 : 3
                y: 3
                width: 22
                height: 22
                radius: 11
                color: root.powered ? "#07080a" : "#cdd6f4"
                Behavior on x {
                    NumberAnimation {
                        duration: 170
                        easing.type: Easing.OutCubic
                    }
                }
            }
            MouseArea {
                enabled: !!root.adapter && !action.running
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.run(root.powered ? "off" : "on", "")
            }
        }
    }
    Label {
        x: 12
        y: 73
        height: 34
        width: parent.width - 24
        color: root.notice ? "#ff919b" : "#85899c"
        font.pixelSize: 13
        text: root.notice || (root.powered ? "Devices" : "")
    }
    Label {
        anchors.centerIn: parent
        visible: !root.rows.length
        color: "#85899c"
        text: !root.adapter ? "No Bluetooth adapter found" : !root.powered ? "Bluetooth is off" : scan.running ? "Searching…" : root.searched ? "No devices found" : "Scan to find nearby devices"
    }
    ListView {
        id: list
        y: 107
        width: parent.width
        height: Math.max(0, parent.height - y)
        clip: true
        spacing: 9
        boundsBehavior: Flickable.StopAtBounds
        model: root.rows
        delegate: Card {
            id: row
            required property var modelData
            readonly property bool confirming: root.confirm === modelData.address
            readonly property bool busy: root.pending === modelData.address
            width: list.width
            height: 70
            Rectangle {
                x: 10
                y: 15
                width: 40
                height: 40
                radius: 20
                color: row.modelData.connected ? root.accent : "#24252b"
                Label {
                    anchors.centerIn: parent
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 18
                    color: row.modelData.connected ? "#07080a" : "#cdd6f4"
                    text: row.modelData.icon.includes("head") ? "󰋋" : row.modelData.icon.includes("keyboard") ? "󰌌" : row.modelData.icon.includes("mouse") ? "󰍽" : "󰂯"
                }
            }
            Label {
                x: 61
                y: 14
                width: buttons.x - x - 8
                text: row.modelData.label
                font.weight: Font.DemiBold
            }
            Label {
                x: 61
                y: 36
                width: buttons.x - x - 8
                font.pixelSize: 12
                color: row.confirming ? "#ff919b" : row.modelData.connected ? root.accent : "#85899c"
                text: row.confirming ? "Forget this device?" : row.busy ? "Updating…" : row.modelData.connected ? "Connected" : row.modelData.known ? "Paired" : row.modelData.address
            }
            Row {
                id: buttons
                anchors.right: parent.right
                anchors.rightMargin: 12
                height: parent.height
                spacing: 7
                enabled: !action.running
                Button {
                    text: row.confirming ? "Cancel" : row.modelData.connected ? "Disconnect" : row.modelData.known ? "Connect" : "Pair"
                    onClicked: {
                        if (row.confirming)
                            root.confirm = "";
                        else
                            root.run(row.modelData.connected ? "disconnect" : row.modelData.known ? "connect" : "pair", row.modelData.address);
                    }
                }
                Button {
                    visible: row.modelData.known
                    text: "Forget"
                    ink: row.confirming ? "#ff919b" : "#aeb4c9"
                    onClicked: {
                        if (row.confirming)
                            root.run("forget", row.modelData.address);
                        else
                            root.confirm = row.modelData.address;
                    }
                }
            }
        }
    }
}
