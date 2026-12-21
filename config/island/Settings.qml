import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Bluetooth

Item {
    id: root
    property color accent: "#94dfd4"
    property string monitorName: ""
    property real elapsed: 320
    signal dismissed
    signal navigate(string destination)
    property string detail: ""
    property string message: ""
    property var wifi: ({})
    property bool dnd: false
    property bool night: false
    property bool awake: false
    property string profile: ""
    property string retained: ""
    property int temperature: 4000
    Timer {
        id: dispose
        interval: 175
        onTriggered: root.retained = ""
    }
    Process {
        id: profileRead
        command: ["powerprofilesctl", "get"]
        stdout: StdioCollector {
            onStreamFinished: root.profile = text.trim()
        }
    }
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var audio: Pipewire.defaultAudioSink?.audio ?? null
    readonly property var mic: Pipewire.defaultAudioSource?.audio ?? null
    readonly property var titles: ({
            network: "Wi-Fi",
            bt: "Bluetooth",
            display: "Display",
            audio: "Sound",
            focus: "Focus",
            night: "Night Light",
            profiles: "Power Profiles",
            more: "System Settings",
            history: "Notifications"
        })
    readonly property color ink: "#cbd4ee"
    readonly property color muted: "#898da1"
    readonly property real pageWidth: width - 32
    property var live: []
    property var recent: []
    property date since: new Date()
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource].filter(n => !!n)
    }
    Brightness {
        id: bright
        monitorName: root.monitorName
    }
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
    function focusInput() {
        forceActiveFocus();
    }
    function open(name) {
        if (detail === name)
            return;
        message = "";
        dispose.stop();
        if (name)
            retained = name;
        else
            dispose.restart();
        if (name === "profiles")
            profileRead.running = true;
        detail = name;
        forceActiveFocus();
        if (!name) {
            bright.refresh();
            refresh();
        }
    }
    function refresh() {
        if (detail === "profiles" && !profileRead.running)
            profileRead.running = true;
        if (!fetch.running)
            fetch.running = true;
    }
    function run(args) {
        if (control.running)
            return;
        message = "";
        control.command = args;
        control.running = true;
    }
    function toggle(key) {
        if (key === "wifi")
            run(["omarchy-network-wifi", wifi.radio === "on" ? "off" : "on"]);
        else if (key === "bt" && adapter)
            run(["omarchy-bluetooth", adapter.enabled ? "off" : "on"]);
        else if (key === "mic" && mic)
            mic.muted = !mic.muted;
        else if (key === "night")
            run(["omarchy-toggle-nightlight"]);
        else if (key === "focus")
            run(["omarchy-toggle-notification-silencing"]);
        else if (key === "awake")
            run(["omarchy-toggle-idle"]);
    }
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Escape || e.key === Qt.Key_Back) {
            if (detail)
                open("");
            else
                dismissed();
        } else if (!detail && e.key === Qt.Key_Comma)
            open("more");
        else if (!detail && [Qt.Key_Left, Qt.Key_Right].includes(e.key) && audio)
            audio.volume = Math.max(0, Math.min(1, audio.volume + (e.key === Qt.Key_Right ? .05 : -.05)));
        else
            return;
        e.accepted = true;
    }
    Process {
        id: fetch
        command: ["bash", "-c", "omarchy-toggle-nightlight --status; omarchy-toggle-idle --status; omarchy-shell notifications isDnd; omarchy-network-wifi status --json"]
        stdout: StdioCollector {
            onStreamFinished: {
                const a = text.trim().split("\n");
                try {
                    let n = JSON.parse(a[0]);
                    root.night = n.enabled;
                    if (n.enabled)
                        root.temperature = n.temperature;
                    root.awake = JSON.parse(a[1]).enabled;
                    root.dnd = a[2] === "on";
                    root.wifi = JSON.parse(a.slice(3).join("\n"));
                } catch (e) {
                    console.warn("Unable to refresh control center status");
                }
            }
        }
    }
    Timer {
        interval: 3500
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
    Process {
        id: control
        onExited: code => {
            if (code !== 0) {
                root.message = "Couldn’t apply change";
                clearError.restart();
            }
            retry.restart();
        }
    }
    Timer {
        id: retry
        interval: 220
        onTriggered: root.refresh()
    }
    Timer {
        id: clearError
        interval: 3200
        onTriggered: root.message = ""
    }
    FileView {
        path: Quickshell.env("HOME") + "/.local/state/omarchy/notifications/live.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                root.live = JSON.parse(text()).reverse();
            } catch (e) {
                root.live = [];
            }
        }
    }
    FileView {
        path: Quickshell.env("HOME") + "/.local/state/omarchy/notifications/history.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                let items = JSON.parse(text());
                if (items.length)
                    root.since = new Date((items[0].closed_ts || items[0].ts) * 1000);
                root.recent = items;
            } catch (e) {
                root.recent = [];
            }
        }
    }
    component Label: Text {
        color: root.ink
        font.family: "SF Pro Text"
        font.pixelSize: 14
        font.weight: Font.Medium
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
    component Card: Rectangle {
        color: "#0e0e11"
        border.color: "#18181b"
        border.width: 1
        radius: 23
    }
    component Tile: Card {
        id: tile
        required property string name
        required property string glyph
        required property string status
        required property bool on
        width: (root.pageWidth - 12) / 2
        height: 62.5
        radius: 31.25
        color: body.containsMouse ? "#1b1c21" : "#0e0e11"
        Behavior on color {
            ColorAnimation {
                duration: 110
            }
        }
        MouseArea {
            id: body
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.open(tile.glyph === "wifi" ? "network" : tile.glyph === "moon" ? "night" : tile.glyph)
        }
        Rectangle {
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 43
            height: 43
            radius: 22
            color: tile.on ? root.accent : "#25262c"
            Behavior on color {
                ColorAnimation {
                    duration: 165
                }
            }
            scale: iconHit.pressed ? .91 : iconHit.containsMouse ? 1.045 : 1
            Behavior on scale {
                NumberAnimation {
                    duration: 110
                    easing.type: Easing.OutCubic
                }
            }
            Symbol {
                anchors.centerIn: parent
                glyph: tile.glyph
                ink: tile.on ? "#0c1516" : root.ink
                width: 19
                height: 19
            }
            MouseArea {
                id: iconHit
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggle(tile.glyph === "moon" ? "night" : tile.glyph)
            }
        }
        Label {
            x: 65
            y: 14
            width: parent.width - 75
            text: tile.name
            font.weight: Font.DemiBold
            font.pixelSize: 14
        }
        Label {
            x: 65
            y: 33
            width: parent.width - 75
            text: tile.status
            font.pixelSize: 12
            color: root.muted
        }
    }
    component SliderCard: Card {
        id: bar
        property bool sound: false
        readonly property bool silent: sound && !!root.audio?.muted
        readonly property real level: sound ? Math.min(1, root.audio?.volume ?? 0) : bright.level
        width: root.pageWidth
        height: 62.5
        radius: 21
        function change(v) {
            const value = Math.max(0, Math.min(1, v));
            if (sound) {
                if (root.audio) {
                    root.audio.volume = value;
                    if (value > 0)
                        root.audio.muted = false;
                }
            } else
                bright.setLevel(value);
        }
        Label {
            x: 16
            y: 7
            text: bar.sound ? "Sound" : "Display"
            font.weight: Font.DemiBold
        }
        Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: 13
            y: 4
            width: 23
            height: 23
            radius: 12
            color: header.containsMouse ? "#30313b" : "#1b1c21"
            Behavior on color { ColorAnimation { duration: 100; easing.type: Easing.OutCubic } }
            Symbol {
                anchors.centerIn: parent
                width: 13
                height: 13
                glyph: "arrow"
                ink: root.muted
            }
        }
        MouseArea {
            id: header
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.open(bar.sound ? "audio" : "display")
        }
        Rectangle {
            x: 12
            y: 30
            width: parent.width - 24
            height: 24
            radius: 12
            color: "#060608"
            Rectangle {
                width: bar.level * parent.width
                height: 24
                radius: 12
                color: root.accent
                opacity: bar.silent ? .38 : 1
                Behavior on width {
                    enabled: !drag.pressed
                    NumberAnimation {
                        duration: 125
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on opacity {
                    NumberAnimation {
                        duration: 120
                    }
                }
            }
            Symbol {
                x: 11
                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 16
                glyph: bar.sound ? (bar.silent ? "muted" : "speaker") : "sun"
                ink: bar.silent || bar.level < .08 ? root.ink : "#0c1516"
            }
            MouseArea {
                id: drag
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                property bool muteTap: false
                onPressed: e => {
                    muteTap = bar.sound && e.x < 34;
                    if (!muteTap)
                        bar.change(e.x / width);
                }
                onPositionChanged: e => {
                    if (pressed && (!muteTap || e.x > 34)) {
                        muteTap = false;
                        bar.change(e.x / width);
                    }
                }
                onReleased: if (muteTap && root.audio)
                    root.audio.muted = !root.audio.muted
                onWheel: e => bar.change(bar.level + (e.angleDelta.y > 0 ? .03 : -.03))
            }
        }
    }
    component Notices: ListView {
        id: list
        clip: true
        spacing: 6
        boundsBehavior: Flickable.StopAtBounds
        delegate: Card {
            required property var modelData
            width: list.width
            height: 73
            Label {
                x: 15
                y: 10
                width: parent.width - 86
                text: parent.modelData.app || "Notification"
                color: root.accent
                font.pixelSize: 12
            }
            Label {
                x: 15
                y: 28
                width: parent.width - 30
                text: parent.modelData.summary || ""
                font.weight: Font.DemiBold
            }
            Label {
                x: 15
                y: 48
                width: parent.width - 30
                text: parent.modelData.body || ""
                color: root.muted
                font.pixelSize: 12
            }
            Label {
                anchors.right: parent.right
                anchors.rightMargin: 15
                y: 10
                text: Qt.formatTime(new Date(parent.modelData.ts * 1000), "HH:mm")
                color: root.muted
                font.pixelSize: 11
            }
        }
    }
    clip: true
    Item {
        id: home
        width: root.width
        height: root.height
        enabled: !root.detail
        opacity: enabled ? 1 : 0
        visible: opacity > 0
        x: enabled ? 0 : -55
        Behavior on opacity {
            NumberAnimation {
                duration: 145
                easing.type: Easing.OutCubic
            }
        }
        Behavior on x {
            NumberAnimation {
                duration: 185
                easing.type: Easing.OutCubic
            }
        }
        Label {
            x: 24
            y: 14
            opacity: Math.min(1, Math.max(0, (root.elapsed - 24) / 85))
            text: Qt.formatTime(clock.date, "HH:mm")
            font.family: "SF Compact Display"
            font.pixelSize: 16
            font.weight: Font.DemiBold
            MouseArea {
                anchors.fill: parent
                anchors.margins: -9
                cursorShape: Qt.PointingHandCursor
                onClicked: root.open("more")
            }
        }
        Tile {
            x: 16
            y: 46
            glyph: "wifi"
            name: "Wi-Fi"
            status: root.wifi.connected ? root.wifi.ssid : root.wifi.radio === "on" ? "Not connected" : "Off"
            on: root.wifi.radio === "on"
        }
        Tile {
            x: root.width / 2 + 6
            y: 46
            glyph: "focus"
            name: "Focus"
            status: root.dnd ? "On" : "Off"
            on: root.dnd
        }
        Tile {
            x: 16
            y: 120.5
            glyph: "bt"
            name: "Bluetooth"
            status: !root.adapter ? "Unavailable" : root.adapter.enabled ? "On" : "Off"
            on: !!root.adapter?.enabled
        }
        Tile {
            x: root.width / 2 + 6
            y: 120.5
            glyph: "moon"
            name: "Night Light"
            status: root.night ? "On" : "Off"
            on: root.night
        }
        SliderCard {
            x: 16
            y: 195
        }
        SliderCard {
            x: 16
            y: 269.5
            sound: true
        }
        Card {
            x: 16
            y: 344
            width: root.pageWidth
            height: parent.height - y - 16
            Symbol {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 63
                glyph: "bell"
                ink: root.muted
                z: 1
                visible: !root.live.length
            }
            Rectangle {
                y: 51
                anchors.horizontalCenter: parent.horizontalCenter
                width: 44
                height: 44
                radius: 22
                color: "#25262c"
                visible: !root.live.length
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 105
                text: "All caught up"
                font.weight: Font.DemiBold
                visible: !root.live.length
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 124
                text: "Nothing new since " + Qt.formatTime(root.since, "HH:mm")
                font.pixelSize: 12
                color: root.muted
                visible: !root.live.length
            }
            Notices {
                anchors.fill: parent
                anchors.margins: 5
                model: root.live
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.open("history")
            }
        }
    }
    Item {
        id: page
        width: parent.width
        height: parent.height
        enabled: !!root.detail
        opacity: enabled ? 1 : 0
        visible: opacity > 0
        x: enabled ? 0 : 80
        Behavior on opacity {
            NumberAnimation {
                duration: 145
                easing.type: Easing.OutCubic
            }
        }
        Behavior on x {
            NumberAnimation {
                duration: 185
                easing.type: Easing.OutCubic
            }
        }
        Rectangle {
            x: 16
            y: 12
            width: 32
            height: 32
            radius: 16
            color: back.containsMouse ? "#282931" : "#191a1e"
            Behavior on color { ColorAnimation { duration: 100; easing.type: Easing.OutCubic } }
            Symbol {
                anchors.centerIn: parent
                rotation: 180
                glyph: "arrow"
                width: 17
                height: 17
            }
            MouseArea {
                id: back
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.open("")
            }
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 18
            text: root.titles[root.retained] || ""
            font.weight: Font.DemiBold
            font.pixelSize: 16
        }
        Loader {
            id: inner
            x: 10
            y: 54
            width: 448
            height: 506
            source: ({
                    network: "NetworkDetail.qml",
                    bt: "BluetoothDetail.qml",
                    audio: "AudioDetail.qml",
                    display: "DisplayDetail.qml"
                })[root.retained] || ""
            onLoaded: {
                item.accent = root.accent;
                if (item.monitorName !== undefined)
                    item.monitorName = root.monitorName;
            }
        }
        Notices {
            x: 10
            y: 54
            width: 448
            height: 506
            visible: root.retained === "history"
            model: visible ? root.live.concat(root.recent) : []
        }
        Label {
            visible: root.retained === "history" && !root.live.length && !root.recent.length
            text: "All caught up"
            anchors.centerIn: parent
        }
        Column {
            x: 16
            y: 56
            spacing: 7
            Repeater {
                model: root.retained === "more" ? ["audio", "display", "network", "bt", "awake", "profiles", "themes", "walls", "calendar", "power"] : root.retained === "profiles" ? ["performance", "balanced", "power-saver"] : root.retained === "night" ? ["night", "warmer", "cooler"] : root.retained === "focus" ? ["focus", "awake"] : []
                Card {
                    required property string modelData
                    width: root.pageWidth
                    height: 42
                    Label {
                        x: 16
                        anchors.verticalCenter: parent.verticalCenter
                        text: ({
                                performance: "Performance",
                                balanced: "Balanced",
                                "power-saver": "Power Saver",
                                awake: "Stay Awake",
                                themes: "Themes",
                                walls: "Wallpapers",
                                calendar: "Calendar",
                                power: "Session",
                                warmer: "Warmer",
                                cooler: "Cooler",
                                focus: "Do Not Disturb"
                            })[parent.modelData] || root.titles[parent.modelData] || ""
                    }
                    Label {
                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        color: root.accent
                        text: root.retained === "profiles" ? (parent.modelData === root.profile ? "✓" : "") : parent.modelData === "awake" ? (root.awake ? "On" : "Off") : parent.modelData === "focus" ? (root.dnd ? "On" : "Off") : parent.modelData === "night" ? (root.night ? root.temperature + " K" : "Off") : "›"
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const k = parent.modelData;
                            if (root.retained === "profiles")
                                root.run(["powerprofilesctl", "set", k]);
                            else if (["night", "awake", "focus"].includes(k))
                                root.toggle(k);
                            else if (["themes", "walls", "calendar", "power"].includes(k))
                                root.navigate(k);
                            else if (k === "warmer" || k === "cooler") {
                                if (!root.night)
                                    root.toggle("night");
                                else
                                    root.run(["hyprctl", "hyprsunset", "temperature", String(Math.min(5900, Math.max(2000, root.temperature + (k === "warmer" ? -250 : 250))))]);
                            } else
                                root.open(k);
                        }
                    }
                }
            }
        }
    }
    Label {
        visible: !!root.message
        text: root.message
        anchors.right: parent.right
        anchors.rightMargin: 22
        y: 16
        font.pixelSize: 12
        color: "#ff9090"
    }
}
