import QtQuick
import Quickshell.Io

Item {
    id: net
    property color accent: "#90dfd2"
    property var link: ({})
    property var networks: []
    property string wired: "Checking…"
    property var selected: null
    property string feedback: ""
    readonly property bool radio: link.radio === "on"
    readonly property bool enterprise: !!selected && /802\.1x|enterprise|eap/i.test(selected.security)
    function poll() {
        if (!status.running)
            status.running = true;
        if (!ethernet.running)
            ethernet.running = true;
        if (!listing.running && !selected)
            listing.running = true;
    }
    function run(args, secret) {
        if (action.running)
            return;
        feedback = "";
        action.pending = secret || "";
        action.command = ["omarchy-network-wifi"].concat(args);
        action.running = true;
    }
    function prompt(ap) {
        selected = ap;
        feedback = "";
        if (enterprise)
            identity.forceActiveFocus();
        else
            password.forceActiveFocus();
    }
    function clearEntry() {
        password.clear();
        identity.clear();
        selected = null;
    }
    function join() {
        if (!selected || !password.text || (enterprise && !identity.text.trim()))
            return;
        let args = ["connect", "--password-stdin"];
        if (enterprise)
            args.push("--identity", identity.text.trim());
        args.push("--", selected.ssid);
        run(args, password.text);
        clearEntry();
    }
    function choose(ap) {
        if (action.running)
            return;
        if (ap.connected)
            run(["disconnect"]);
        else if (ap.known || !ap.security || ap.security === "--" || ap.security === "Open")
            run(["connect", "--", ap.ssid]);
        else
            prompt(ap);
    }
    Timer {
        interval: 6000
        running: net.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: net.poll()
    }
    Timer {
        id: retry
        interval: 750
        onTriggered: net.poll()
    }
    Process {
        id: status
        command: ["omarchy-network-wifi", "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    net.link = JSON.parse(text);
                } catch (e) {
                    net.feedback = "Couldn’t read Wi-Fi status";
                }
            }
        }
    }
    Process {
        id: ethernet
        command: ["env", "LC_ALL=C", "nmcli", "-t", "-f", "TYPE,STATE", "device", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                net.wired = text.includes("ethernet:connected") ? "Connected" : text.includes("ethernet:") ? "Not connected" : "No adapter";
            }
        }
    }
    Process {
        id: listing
        command: ["omarchy-network-wifi", "list", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    net.networks = JSON.parse(text);
                } catch (e) {
                    net.networks = [];
                }
            }
        }
    }
    Process {
        id: action
        property string pending: ""
        stdinEnabled: true
        onStarted: {
            if (pending)
                write(pending + "\n");
            pending = "";
        }
        onExited: code => {
            pending = "";
            if (code !== 0)
                net.feedback = command[1] === "connect" ? "Couldn’t join. Check the password and try again." : "Couldn’t complete the request.";
            net.poll();
            retry.restart();
        }
    }
    component Label: Text {
        font.family: "SF Pro Text"
        font.pixelSize: 14
        color: "#cdd6f4"
        textFormat: Text.PlainText
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }
    component Button: Rectangle {
        id: button
        signal activated
        property alias text: caption.text
        property bool primary: false
        color: primary ? net.accent : hit.containsMouse ? "#373741" : "#23232b"
        Behavior on color { ColorAnimation { duration: 100; easing.type: Easing.OutCubic } }
        width: caption.implicitWidth + 24
        height: 31
        radius: 16
        opacity: enabled ? 1 : 0.5
        Label {
            id: caption
            anchors.centerIn: parent
            font.pixelSize: 12
            font.weight: Font.DemiBold
            color: button.primary ? "black" : "#cdd6f4"
        }
        MouseArea {
            id: hit
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: button.activated()
        }
    }
    Rectangle {
        width: parent.width
        height: 110
        radius: 24
        color: "#0e0e11"
        border.color: "#1b1b20"
        Label {
            x: 17
            y: 12
            width: parent.width - 120
            height: 21
            text: net.link.connected ? net.link.ssid : "Wi-Fi"
            font.weight: Font.DemiBold
        }
        Label {
            x: 17
            y: 34
            height: 18
            width: parent.width - 112
            font.pixelSize: 12
            color: "#85899c"
            text: !net.link.available ? "No adapter" : net.link.connected ? [net.link.ip, net.link.freq_mhz ? Math.floor(net.link.freq_mhz / 1000) + " GHz" : "", net.link.signal + "%"].filter(Boolean).join("   ·   ") : net.radio ? "Not connected" : "Off"
        }
        Button {
            anchors.right: parent.right
            anchors.rightMargin: 16
            y: 16
            enabled: !!net.link.available && !action.running
            primary: net.radio
            text: net.radio ? "On" : "Off"
            onActivated: {
                net.clearEntry();
                net.run([net.radio ? "off" : "on"]);
            }
        }
        Rectangle {
            x: 17
            y: 62
            height: 1
            width: parent.width - 34
            color: "#222227"
        }
        Label {
            x: 17
            y: 63
            height: 47
            text: "Ethernet"
            font.weight: Font.Medium
        }
        Label {
            anchors.right: parent.right
            anchors.rightMargin: 17
            y: 63
            height: 47
            text: net.wired
            color: "#85899c"
            font.pixelSize: 13
        }
    }
    Label {
        x: 12
        y: 113
        height: 48
        text: net.selected ? "Join network" : "Nearby networks"
        font.weight: Font.DemiBold
    }
    Button {
        anchors.right: parent.right
        anchors.rightMargin: 8
        y: 122
        visible: !net.selected && net.radio
        enabled: !action.running
        text: action.running ? "Working…" : "Rescan"
        onActivated: net.run(["scan"])
    }
    Label {
        id: error
        visible: !!net.feedback
        y: 161
        x: 12
        width: parent.width - 24
        height: visible ? 30 : 0
        color: "#ff9999"
        font.pixelSize: 12
        text: net.feedback
    }
    Label {
        visible: !net.selected && (!net.radio || !net.networks.length)
        anchors.centerIn: parent
        color: "#85899c"
        text: !net.radio ? "Wi-Fi is off" : listing.running ? "Searching…" : "No nearby networks"
    }
    ListView {
        id: list
        visible: !net.selected && net.radio
        y: error.y + error.height
        width: parent.width
        height: parent.height - y
        clip: true
        spacing: 6
        model: net.networks
        boundsBehavior: Flickable.StopAtBounds
        delegate: Rectangle {
            id: row
            required property var modelData
            width: list.width
            height: 58
            radius: 19
            color: area.containsMouse ? "#18181d" : "#0e0e11"
            Behavior on color { ColorAnimation { duration: 100; easing.type: Easing.OutCubic } }
            Row {
                x: 16
                y: 21
                spacing: 2
                height: 16
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        anchors.bottom: parent.bottom
                        width: 4
                        height: 4 + 4 * index
                        radius: 1.5
                        color: row.modelData.signal > index * 25 ? net.accent : "#393941"
                    }
                }
            }
            Label {
                x: 53
                y: 9
                height: 21
                width: parent.width - 170
                text: row.modelData.ssid
                font.weight: Font.Medium
            }
            Label {
                x: 53
                y: 31
                height: 18
                width: parent.width - 170
                text: [row.modelData.connected ? "Connected" : row.modelData.known ? "Saved" : "", row.modelData.security || "Open", row.modelData.signal + "%"].filter(Boolean).join("   ·   ")
                font.pixelSize: 12
                color: row.modelData.connected ? net.accent : "#85899c"
            }
            MouseArea {
                id: area
                anchors.fill: parent
                enabled: !action.running
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (!row.modelData.connected)
                    net.choose(row.modelData)
            }
            Button {
                anchors.right: parent.right
                anchors.rightMargin: 13
                y: 13
                enabled: !action.running
                text: row.modelData.connected ? "Disconnect" : "Join"
                onActivated: net.choose(row.modelData)
            }
        }
    }
    component Field: Rectangle {
        radius: 12
        color: "#1c1c22"
        height: 44
        width: parent.width
    }
    component Entry: TextInput {
        property string hint
        font.family: "SF Pro Text"
        font.pixelSize: 14
        color: "#cdd6f4"
        anchors.fill: parent
        anchors.margins: 11
        clip: true
        verticalAlignment: Text.AlignVCenter
        Label {
            visible: !parent.text
            text: parent.hint
            color: "#85899c"
            anchors.verticalCenter: parent.verticalCenter
        }
        Keys.onEscapePressed: net.clearEntry()
    }
    Rectangle {
        visible: !!net.selected
        y: 161
        width: parent.width
        height: fields.height + 36
        radius: 24
        color: "#0e0e11"
        Column {
            id: fields
            x: 18
            y: 18
            spacing: 12
            width: parent.width - 36
            Label {
                width: parent.width
                text: net.selected?.ssid ?? ""
                font.weight: Font.DemiBold
            }
            Field {
                visible: net.enterprise
                Entry {
                    id: identity
                    hint: "Username"
                    onAccepted: password.forceActiveFocus()
                }
            }
            Field {
                Entry {
                    id: password
                    hint: "Password"
                    echoMode: TextInput.Password
                    inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                    onAccepted: net.join()
                }
            }
            Row {
                anchors.right: parent.right
                spacing: 8
                Button {
                    text: "Cancel"
                    onActivated: net.clearEntry()
                }
                Button {
                    text: "Join"
                    primary: true
                    enabled: !!password.text && (!net.enterprise || !!identity.text.trim())
                    onActivated: net.join()
                }
            }
        }
    }
}
