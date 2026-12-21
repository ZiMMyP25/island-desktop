import "SettingsIndex.js" as SettingsIndex
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets

Item {
    id: root
    property real elapsed: 320
    property string mode: "apps"
    property color accent: "#7aa2f7"
    signal dismissed
    signal navigate(string destination)
    readonly property bool walls: mode === "walls"
    readonly property bool themes: mode === "themes"
    property var dataSet: ({
            themes: [],
            walls: [],
            current: ""
        })
    readonly property var apps: [...DesktopEntries.applications.values].sort((a, b) => a.name.toLowerCase().localeCompare(b.name.toLowerCase()))
    readonly property var results: {
        if (calc)
            return [];
        const q = input.text.slice(menu ? 1 : 0).toLowerCase().trim();
        const all = menu ? tools : clipMode ? clips : walls ? dataSet.walls : themes ? dataSet.themes : apps;
        if (!q) return all;
        const normal = a => (a.name + " " + (a.genericName || "") + " " + (a.comment || "")).toLowerCase();
        if (mode !== "apps" || tool) return all.filter(a => normal(a).includes(q));
        const pool = [...(menu ? tools : [settingsEntry]), ...pages, ...(menu ? [] : apps), ...systemPages];
        const words = q.split(/\s+/);
        return pool.filter(a => {
            const text = normal(a) + " " + (a.keywords || "").toString().toLowerCase() + (a.action ? " settings" : "");
            return words.every(w => text.includes(w));
        }).sort((a,b) => rank(a,q) - rank(b,q));
    }
    function rank(a,q) {
        const n = a.name.toLowerCase();
        if (a.route && a.route.replace(/[.-]/g, " ").endsWith(q) && n === q.split(" ").pop()) return 1;
        if (n === q) return a.route ? 2 : 0;
        if (n.startsWith(q)) return a.route ? 4 : 1;
        if (n.includes(q)) return a.route ? 5 : 2;
        if (a.action || (a.route && a.keywords.includes(q))) return 3;
        return a.route ? 7 : 6;
    }
    property var systemPages: []
    FileView {
        path: Quickshell.env("OMARCHY_PATH") + "/default/omarchy/omarchy-menu.jsonc"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.systemPages = SettingsIndex.build(text())
    }
    property string tool: ""
    readonly property bool calc: mode === "calc" || tool === "calc"
    readonly property bool clipMode: mode === "clip" || tool === "clip"
    readonly property bool menu: mode === "apps" && !tool && input.text.startsWith(">")
    readonly property int preferredHeight: walls ? 272 : themes ? 368 : calc ? 158 : 85 + 47 * Math.max(1, Math.min(6, results.length))
    readonly property var pages: [
        {name:"Notification History", genericName:"Recent alerts", action:"history", icon:"preferences-desktop-notification"},
        {name:"Stay Awake", genericName:"Idle lock and sleep", action:"focus", icon:"preferences-system-power"},
        {name:"Themes", genericName:"Appearance and colors", action:"themes", icon:"preferences-desktop-theme"},
        {name:"Wallpapers", genericName:"Desktop background", action:"walls", icon:"preferences-desktop-wallpaper"},
        {name:"Calendar", genericName:"Date and time", action:"calendar", icon:"office-calendar"},
        {name:"Power Menu", genericName:"Lock, restart and shutdown", action:"power", icon:"system-shutdown"},
        {
            name: "Sound",
            genericName: "Audio output, speakers and microphone",
            keywords: "volume mixer headphones mic input sound output mute", action: "audio",
            icon: "audio-volume-high"
        },
        {
            name: "Display",
            genericName: "Displays, monitors, resolution and brightness",
            keywords: "refresh rate hz scale scaling dpi", action: "display",
            icon: "video-display"
        },
        {
            name: "Wi-Fi",
            genericName: "Network, WiFi and Ethernet",
            action: "network",
            icon: "network-wireless"
        },
        {
            name: "Bluetooth",
            genericName: "Wireless devices and pairing",
            action: "bt",
            icon: "bluetooth"
        },
        {
            name: "Night Light",
            genericName: "Color temperature",
            action: "night",
            icon: "weather-clear-night"
        },
        {
            name: "Power Profiles",
            genericName: "Performance, balanced and power saver",
            action: "profiles",
            icon: "preferences-system-power"
        },
        {
            name: "Focus",
            genericName: "Do Not Disturb",
            action: "focus",
            icon: "notifications-disabled"
        }
    ]
    readonly property var settingsEntry: ({
            name: "System Settings",
            genericName: "Audio, displays, network, Bluetooth and appearance",
            icon: "preferences-system",
            action: "settings"
        })
    readonly property var tools: [settingsEntry,
        {
            name: "Calculator",
            genericName: "Math and percentages",
            icon: "accessories-calculator",
            action: "calc"
        },
        {
            name: "Clipboard",
            genericName: "Copied items",
            icon: "edit-paste",
            action: "clip"
        }
    ]
    property var clips: []
    FileView {
        id: history
        path: root.clipMode ? Quickshell.env("HOME") + "/.local/state/omarchy/clipboard-history.json" : ""
        watchChanges: root.clipMode
        onFileChanged: reload()
        onLoaded: {
            if (!root.clipMode)
                return;
            try {
                root.clips = JSON.parse(text()).map((a, i) => ({
                            idx: i,
                            name: a.type === "image" ? "Image" : (a.text || "").replace(/\s+/g, " ").slice(0, 512),
                            picture: a.type === "image" ? a.path : "",
                            genericName: a.mimeType || a.mime || ""
                        })).filter(a => a.name);
            } catch (_) {
                root.clips = [];
            }
        }
    }
    onClipModeChanged: if (!clipMode)
        clips = []
    function calculate(expr) {
        let s = expr.replace(/\s/g, "").replace(/×/g, "*").replace(/÷/g, "/").replace(/−/g, "-");
        if (!s || s.length > 192)
            return "";
        let i = 0;
        function atom() {
            if (s[i] === "-") {
                ++i;
                return -atom();
            }
            if (s[i] === "(") {
                ++i;
                const x = sum();
                if (s[i++] !== ")")
                    throw Error();
                return x;
            }
            const n = s.slice(i).match(/^(?:\d+\.?\d*|\.\d+)/);
            if (!n)
                throw Error();
            i += n[0].length;
            return Number(n[0]);
        }
        function power() {
            let n = atom();
            if (s[i] === "%") {
                ++i;
                n /= 100;
            }
            if (s[i] === "^") {
                ++i;
                n = Math.pow(n, power());
            }
            return n;
        }
        function product() {
            let n = power();
            while (s[i] === "*" || s[i] === "/") {
                const op = s[i++], b = power();
                n = op === "*" ? n * b : n / b;
            }
            return n;
        }
        function sum() {
            let n = product();
            while (s[i] === "+" || s[i] === "-") {
                const op = s[i++], start = i;
                let b = product();
                if (/^([0-9.]+)%$/.test(s.slice(start, i)))
                    b *= n;
                n += op === "+" ? b : -b;
            }
            return n;
        }
        try {
            const result = sum();
            return i === s.length && isFinite(result) ? String(Number(result.toPrecision(14))) : "";
        } catch (_) {
            return "";
        }
    }
    readonly property string answer: calc ? calculate(input.text) : ""
    property int pos: 0
    readonly property var selected: results[pos] || null
    readonly property string face: Qt.fontFamilies().includes("SF Pro Text") ? "SF Pro Text" : Qt.fontFamilies().includes("SF Compact Display") ? "SF Compact Display" : "SF Pro Display"
    readonly property color ink: "#c7d1ec"
    readonly property color faded: "#888fa4"

    function focusInput() {
        tool = "";
        input.clear();
        pos = 0;
        if (walls || themes)
            discover.running = true;
        input.forceActiveFocus();
    }
    function choose(i) {
        if (calc) {
            if (answer) {
                Quickshell.execDetached(["wl-copy", "--", answer]);
                dismissed();
            }
            return;
        }
        const a = results[i];
        if (!a)
            return;
        if (a.route) {
            dismissed();
            Quickshell.execDetached(["omarchy-menu", "summon", a.route]);
            return;
        }
        if (a.action && !["calc", "clip"].includes(a.action)) {
            navigate(a.action);
            return;
        }
        if (a.action) {
            tool = a.action;
            input.clear();
            pos = 0;
            return;
        }
        if (clipMode) {
            if (a.picture)
                Quickshell.execDetached(["omarchy-clipboard-paste-file", "--copy-only", a.genericName.startsWith("image/") ? a.genericName : "image/png", a.picture]);
            else
                Quickshell.execDetached(["omarchy-clipboard-paste-text", "--copy-only", "--history-index", String(a.idx)]);
        } else if (walls)
            Quickshell.execDetached(["omarchy-theme-bg-set", a.path]);
        else if (themes)
            Quickshell.execDetached(["omarchy-theme-set", a.name]);
        else
            a.execute();
        dismissed();
    }
    function move(delta) {
        if (walls) {
            carousel.step(delta);
            return;
        }
        if (results.length)
            pos = (pos + delta + results.length) % results.length;
    }
    Process {
        id: discover
        command: ["python", "-c", `
from pathlib import Path
import json, subprocess, tomllib
home=Path.home()
state=home/'.local/state/omarchy/current'
cfg=home/'.config/omarchy'
current=(state/'theme.name').read_text().strip()
def images(dirs):
    return sorted(p for d in dirs if d.is_dir() for p in d.iterdir() if p.is_file() and p.suffix.lower() in ('.jpg','.jpeg','.png','.webp','.bmp','.gif'))
themes=[]
for name in subprocess.check_output(['omarchy-theme-list','--folders'], text=True).splitlines():
    dirs=[cfg/'themes'/name,Path(__import__("os").environ["OMARCHY_PATH"])/"themes"/name]
    colors={}
    for d in dirs:
        try:
            colors=tomllib.loads((d/'colors.toml').read_text())
            break
        except (OSError,ValueError): pass
    bg=images([cfg/'backgrounds'/name]+[d/'backgrounds' for d in dirs])
    themes.append(dict(name=name,preview=bg[0].as_uri() if bg else '',tone=colors.get('accent','#7aa2f7'),palette=[colors.get(c,'#808080') for c in 'red green yellow blue magenta cyan'.split()]))
walls=[dict(name=p.name,path=str(p),preview=p.as_uri(),active=p.resolve()==(state/'background').resolve()) for p in images([cfg/'backgrounds'/current,state/'theme/backgrounds'])]
print(json.dumps(dict(current=current,themes=themes,walls=walls)))
`]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text.trim())
                    return;
                root.dataSet = JSON.parse(text);
                if (!input.text)
                    root.pos = Math.max(0, root.results.findIndex(a => root.walls ? a.active : a.name === root.dataSet.current));
            }
        }
    }
    component Label: Text {
        color: root.ink
        font.family: root.face
        font.pixelSize: 14
        font.weight: Font.Medium
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }
    Item {
        id: header
        width: parent.width
        height: root.themes || root.walls ? 56 : 60
        Rectangle {
            x: 17
            anchors.verticalCenter: parent.verticalCenter
            width: 11
            height: 11
            radius: 6
            color: "transparent"
            border.color: root.faded
            Rectangle {
                x: 8
                y: 10
                width: 6
                height: 1
                rotation: 45
                color: root.faded
            }
        }
        TextInput {
            id: input
            x: 44
            width: parent.width - 154
            anchors.verticalCenter: parent.verticalCenter
            font.family: root.face
            font.pixelSize: 14
            color: root.ink
            clip: true
            selectByMouse: true
            onTextChanged: root.pos = 0
            Keys.priority: Keys.BeforeItem
            Keys.onPressed: event => {
                const k = event.key;
                if (k === Qt.Key_Escape && root.tool) {
                    root.tool = "";
                    input.text = ">";
                    root.pos = 0;
                } else if (k === Qt.Key_Escape)
                    root.dismissed();
                else if (event.modifiers & Qt.ControlModifier && [Qt.Key_T, Qt.Key_W, Qt.Key_D, Qt.Key_P, Qt.Key_Comma].includes(k))
                    root.navigate(({
                            84: "themes",
                            87: "walls",
                            68: "calendar",
                            80: "power",
                            44: "settings"
                        })[k]);
                else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                    root.choose(root.pos);
                else if (k === Qt.Key_Down || (root.walls && k === Qt.Key_Right))
                    root.move(1);
                else if (k === Qt.Key_Up || (root.walls && k === Qt.Key_Left))
                    root.move(-1);
                else
                    return;
                event.accepted = true;
            }
            Label {
                visible: !input.text
                text: root.calc ? "Calculate..." : root.clipMode ? "Search what you copied..." : root.walls ? "Search wallpapers..." : root.themes ? "Search themes..." : "Search apps and settings..."
                color: root.faded
                font.weight: Font.Normal
            }
        }
        Label {
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            text: root.walls ? root.dataSet.current : root.themes ? (root.selected ? root.pos + 1 : 0) + "/" + root.results.length : ""
            color: root.faded
            font.pixelSize: 11
        }
        Rectangle {
            x: 15
            width: parent.width - 30
            height: 1
            y: parent.height
            color: "#1c1c1f"
        }
    }
    Rectangle {
        visible: root.calc
        x: 15
        y: 71
        width: parent.width - 30
        height: 72
        radius: 10
        color: "#1a1c20"
        Label {
            x: 11
            y: 10
            width: parent.width - 22
            text: input.text + " ="
            color: root.faded
            font.pixelSize: 12
        }
        Label {
            x: 11
            y: 30
            width: parent.width - 22
            text: root.answer || "…"
            font.pixelSize: 25
            font.weight: Font.DemiBold
        }
        MouseArea {
            anchors.fill: parent
            onClicked: root.choose(0)
        }
    }
    Label {
        visible: !root.calc && !root.results.length
        anchors.centerIn: parent
        text: "No matches"
        color: root.faded
    }
    ListView {
        visible: !root.walls
        opacity: Math.max(0, Math.min(1, (root.elapsed - 35) / 115))
        x: 15
        y: root.themes ? 68 : 71
        width: parent.width - 30
        height: Math.max(0, parent.height - y - 9)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: visible ? root.results : []
        currentIndex: root.pos
        highlightMoveDuration: 110
        delegate: Rectangle {
            required property int index
            required property var modelData
            readonly property bool expanded: root.themes && index === root.pos
            width: ListView.view.width
            height: expanded ? 100 : 47
            radius: 10
            Behavior on height {
                NumberAnimation {
                    duration: 185
                    easing.type: Easing.OutCubic
                }
            }
            color: index === root.pos && !root.themes ? "#1a1c20" : mouse.containsMouse ? "#111216" : "transparent"
            Behavior on color { ColorAnimation { duration: 100; easing.type: Easing.OutCubic } }
            Rectangle {
                visible: parent.index === root.pos && !root.themes
                x: 2
                y: 12
                width: 3
                height: 23
                radius: 2
                color: root.accent
            }
            Rectangle {
                visible: !root.clipMode || !!modelData.picture
                x: 11
                y: 7
                width: modelData.picture ? 60 : 33
                height: 33
                radius: 9
                color: "#0cffffff"
                Image {
                    anchors.centerIn: parent
                    width: modelData.picture ? 60 : 20
                    height: modelData.picture ? 33 : 20
                    sourceSize: Qt.size(64, 64)
                    fillMode: Image.PreserveAspectFit
                    source: modelData.picture ? "file://" + modelData.picture : modelData.icon ? Quickshell.iconPath(modelData.icon, "application-x-executable") : ""
                }
                Rectangle {
                    visible: root.themes
                    anchors.centerIn: parent
                    width: 13
                    height: 13
                    radius: 7
                    color: modelData.tone || root.accent
                }
            }
            Label {
                x: root.clipMode ? (modelData.picture ? 82 : 11) : 56
                y: root.themes || (root.clipMode && !modelData.picture) ? 15 : 7
                width: parent.width - 140
                text: modelData.name
            }
            Label {
                x: modelData.picture ? 82 : 56
                y: 25
                width: parent.width - 68
                visible: !root.themes
                text: modelData.genericName || modelData.comment || ""
                font.pixelSize: 12
                font.weight: Font.Normal
                color: root.faded
            }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 11
                y: 20
                spacing: 4
                Repeater {
                    model: modelData.palette || []
                    Rectangle {
                        width: 7
                        height: 7
                        radius: 4
                        color: modelData
                    }
                }
            }
            ClippingRectangle {
                opacity: Math.max(0, Math.min(1, (parent.height - 47) / 53))
                visible: opacity > 0
                x: 0
                y: 0
                width: parent.width
                height: parent.height - 3
                radius: 18
                color: "#191b24"
                Image {
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: 680
                    source: root.themes && Math.abs(index - root.pos) <= 2 && modelData ? modelData.preview : ""
                }
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop {
                            position: 0.52
                            color: "#191b24"
                        }
                        GradientStop {
                            position: 0.83
                            color: "transparent"
                        }
                    }
                }
                Rectangle {
                    x: 17
                    y: 30
                    width: 8
                    height: 8
                    radius: 4
                    color: modelData?.tone || root.accent
                }
                Label {
                    x: 33
                    y: 21
                    text: root.themes && modelData ? modelData.name : ""
                    font.pixelSize: 21
                    font.weight: Font.DemiBold
                }
                Row {
                    x: 17
                    y: 59
                    spacing: 6
                    Repeater {
                        model: modelData?.palette || []
                        Rectangle {
                            width: 11
                            height: 11
                            radius: 6
                            color: modelData
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.choose(root.pos)
                }
            }
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                onPositionChanged: if (!root.themes)
                    root.pos = index
                onClicked: root.choose(index)
            }
        }
    }
    Item {
        id: carousel
        visible: root.walls
        x: 15
        width: parent.width - 30
        y: 57
        height: Math.max(0, parent.height - 57)
        clip: true
        readonly property int count: root.walls ? root.results.length : 0
        property real cursor: 0
        property int targetIndex: 0
        property real wheelDelta: 0
        function resetPosition() {
            glide.stop();
            cursor = targetIndex = root.pos;
            wheelDelta = 0;
        }
        Connections {
            target: root
            function onResultsChanged() { carousel.resetPosition(); }
            function onPosChanged() {
                if (carousel.count && ((carousel.targetIndex % carousel.count) + carousel.count) % carousel.count !== root.pos)
                    carousel.resetPosition();
            }
        }
        function step(delta) {
            if (count < 2 || !delta) return;
            glide.stop();
            targetIndex += delta;
            root.pos = ((targetIndex % count) + count) % count;
            glide.to = targetIndex;
            glide.start();
        }
        NumberAnimation {
            id: glide
            target: carousel
            property: "cursor"
            duration: 185
            easing.type: Easing.OutCubic
        }
        Repeater {
            model: root.walls ? root.results : []
            ClippingRectangle {
                required property var modelData
                required property int index
                // Wrap off-centre cards where their opacity reaches zero.
                readonly property real d: {
                    const n = Math.max(1, carousel.count);
                    const offset = index - carousel.cursor;
                    return offset - n * Math.floor((offset + Math.floor((n - 1) / 2) + 0.5) / n);
                }
                readonly property real distance: Math.abs(d)
                readonly property real near: Math.max(0, 1 - distance)
                readonly property real side: Math.max(0, Math.min(1, 2 - distance))
                readonly property real edge: Math.min(3.6, (d < 0 ? Math.floor((carousel.count - 1) / 2) : Math.floor(carousel.count / 2)) + 0.5)
                width: 226
                height: 138
                scale: (138 + 18 * side + 70 * near) / width
                x: parent.width / 2 - width / 2 + 154 * d + 54 * Math.max(-1, Math.min(1, d))
                y: (parent.height - height - 32) / 2
                radius: 20
                color: "#191b24"
                visible: distance < edge
                opacity: (0.35 + 0.30 * side + 0.35 * near) * Math.max(0, Math.min(1, (edge - distance) * 2))
                Image {
                    anchors.fill: parent
                    asynchronous: true
                    sourceSize.width: 320
                    fillMode: Image.PreserveAspectCrop
                    source: distance < 6 ? modelData.preview : ""
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 115; easing.type: Easing.OutCubic } }
                }
                Rectangle {
                    visible: modelData.active
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    y: 10
                    width: 8
                    height: 8
                    radius: 4
                    color: root.accent
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (index === root.pos) root.choose(index);
                        else carousel.step(Math.round(carousel.cursor + d) - carousel.targetIndex);
                    }
                }
            }
        }
        WheelHandler {
            onWheel: event => {
                const delta = event.pixelDelta.y ? event.pixelDelta.y * 1.5 : event.angleDelta.y;
                if (delta * carousel.wheelDelta < 0) carousel.wheelDelta = 0;
                carousel.wheelDelta += delta;
                if (Math.abs(carousel.wheelDelta) >= 120) {
                    carousel.step(-Math.sign(carousel.wheelDelta));
                    carousel.wheelDelta %= 120;
                }
            }
        }
        Label {
            x: 6
            y: parent.height - 31
            text: root.selected?.name || ""
            font.pixelSize: 11
            color: root.faded
        }
        Label {
            anchors.right: parent.right
            anchors.rightMargin: 6
            y: parent.height - 31
            text: (root.selected ? root.pos + 1 : 0) + "/" + root.results.length
            font.pixelSize: 11
            color: root.faded
        }
    }
}
