import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Widgets

ShellRoot {
    id: root
    // Compile panel definitions in the background without starting their services.
    readonly property var panelDefinitions: ["Search", "Settings", "PowerPanel", "CalendarPanel"].map(name => Qt.createComponent(name + ".qml", Component.Asynchronous))
    property var sizes: ({
            idle: [90, 34],
            home: [654, 150],
            calendar: [360, 312],
            power: [432, 160],
            apps: [542, 392],
            settings: [468, 572],
            themes: [640, 392],
            walls: [1080, 290],
            calc: [542, 170],
            clip: [542, 392]
        })
    readonly property color accent: "#94caff"
    property string body: Qt.fontFamilies().includes("SF Pro Text") ? "SF Pro Text" : "SF Pro Display"
    property string display: Qt.fontFamilies().includes("SF Compact Display") ? "SF Compact Display" : "SF Pro Display"
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
    property bool thermal: true
    property var temps: ["—", "—"]
    Timer {
        running: root.thermal; interval: 3000; repeat: true; triggeredOnStart: true
        onTriggered: probe.running = true
    }
    Process {
        id: probe
        command: ["bash", "-c", `export LC_ALL=C
            sensors -u 'k10temp-*' | awk '/temp1_input:/ {print $2; exit}'
            echo ':'
            timeout 2 nvidia-smi --query-gpu=temperature.gpu --format=csv,noheader,nounits`]
        stdout: StdioCollector {
            onStreamFinished: root.temps = this.text.split(':').map(v => isFinite(parseFloat(v)) ? Math.round(parseFloat(v)) + '°C' : '—')
        }
    }
    readonly property var audio: Pipewire.defaultAudioSink?.audio ?? null
    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }
    Timer { id: volumeTimer; interval: 1250 }
    Connections {
        target: root.audio
        function onVolumeChanged() { volumeTimer.restart() }
        function onMutedChanged() { volumeTimer.restart() }
    }
    signal requested(string page)
    IpcHandler {
        target: "island"
        function toggleTemps(): void { root.thermal = !root.thermal }
        function showVolume(): void { volumeTimer.restart() }
        function toggleControl(key: string): void {
            if (["audio", "bt", "display", "network", "profiles"].includes(key))
                root.requested("toggle-" + key);
        }
        function toggleSettings(): void {
            root.requested("preferences");
        }
        function toggleSearch(): void {
            root.requested("toggle");
        }
        function openPanel(page: string): void {
            if (Object.keys(root.sizes).includes(page) || ["display", "network", "audio", "bt", "focus", "night", "more", "history", "profiles"].includes(page))
                root.requested(page);
        }
    }
    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            anchors {
                top: true
                left: true
                right: true
            }
            color: "transparent"
            WlrLayershell.namespace: "dynamic-island"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: modal ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            exclusiveZone: 54
            implicitHeight: (modal || (closingPanel && introTime < 185)) ? modelData.height : 480
            mask: Region {
                item: win.modal ? backdrop : box
            }
            property var monitor: Hyprland.monitorFor(modelData)
            property int workspace: monitor?.activeWorkspace?.id ?? 1
            property string page: "idle"
            property string prior: "idle"
            property bool modal: page !== "idle" && page !== "home"
            property var size: root.sizes[page]
            property bool closingPanel: page === "idle" && prior !== "idle" && prior !== "home"
            property real lastHeight: 0
            property real lastWidth: 0
            property real panelHeight: modal && panel.item?.preferredHeight ? Math.round(panel.item.preferredHeight * 1.07) : size[1]
            property var players: Mpris.players.values
            property var player: players.find(p => p.isPlaying) ?? players[0] ?? null
            function go(n) {
                const slot = ((n - 1) % 10 + 10) % 10 + 1;
                Hyprland.dispatch("o.workspaces.focus(" + slot + ", " + JSON.stringify(modelData.name) + ")");
            }
            property real introTime: 185
            NumberAnimation {
                id: reveal
                target: win
                property: "introTime"
                from: 0
                to: 185
                duration: 185
            }
            function show(p) {
                const subpage = root.sizes[p] ? "" : p;
                if (subpage)
                    p = "settings";
                if (page !== p) {
                    lastHeight = panelHeight;
                    lastWidth = size[0];
                    prior = page;
                    reveal.restart();
                }
                page = p;
                if (modal)
                    Qt.callLater(() => {
                        if (panel.item) {
                            if (panel.item.mode !== undefined)
                                panel.item.mode = page;
                            panel.item.forceActiveFocus();
                            if (panel.item.focusInput)
                                panel.item.focusInput();
                            if (page === "settings" && panel.item.open)
                                panel.item.open(subpage);
                        }
                    });
            }
            Connections {
                target: root
                function onRequested(page) {
                    if (page.startsWith("toggle-")) {
                        const key = page.slice(7);
                        win.show(win.monitor !== Hyprland.focusedMonitor || (win.page === "settings" && panel.item?.detail === key) ? "idle" : key);
                        return;
                    }
                    win.show(win.monitor !== Hyprland.focusedMonitor ? "idle" : page === "preferences" ? (win.page === "settings" ? "idle" : "settings") : page === "toggle" ? (win.page === "apps" ? "idle" : "apps") : page);
                }
            }
            function collapseIfOutside() {
                if (page === "home" && !hover.hovered)
                    show("idle");
            }
            MouseArea {
                id: backdrop
                anchors.fill: parent
                enabled: win.modal
                acceptedButtons: Qt.AllButtons
                onPressed: win.show("idle")
            }
            RectangularShadow {
                anchors.fill: box
                radius: box.radius
                offset: Qt.vector2d(0, 11)
                blur: 36
                color: "#82000000"
            }
            Rectangle {
                id: box
                y: 15
                anchors.horizontalCenter: parent.horizontalCenter
                readonly property bool showingVolume: volumeTimer.running && win.page === "idle"
                readonly property bool showTemps: root.thermal && win.page === "idle" && !showingVolume
                width: Math.min(win.width - 20, showingVolume ? 266 : showTemps ? 174 : win.size[0])
                height: win.panelHeight
                Behavior on width { NumberAnimation { duration: 185; easing.type: Easing.OutCubic } }
                Behavior on height { NumberAnimation { duration: 185; easing.type: Easing.OutCubic } }
                radius: Math.min(height / 2, 32)
                color: "black"
                antialiasing: true
                readonly property real progress: Math.min(1, Math.max(0, (width - 90) / 564))
                Text {
                    id: movingClock
                    MouseArea {
                        anchors.fill: parent
                        enabled: win.page === "home"
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { root.thermal = !root.thermal; win.show("idle") }
                    }
                    readonly property real p: win.modal ? (win.prior === "home" ? 1 : 0) : win.closingPanel ? 0 : box.progress
                    text: Qt.formatTime(clock.date, "HH:mm")
                    color: "#cdd6f4"
                    font.family: root.display
                    font.pixelSize: 40
                    font.weight: Font.DemiBold
                    transformOrigin: Item.Left
                    scale: win.page === "settings" ? 1 - Math.min(.6, .6 * Math.pow(win.introTime / 72, 3)) : 0.426 + 0.574 * p
                    x: (1 - p) * (box.width - width * scale) / 2 + p * 32 + 21 * p * (1 - p)
                    y: win.page === "settings" ? 40 : (box.height - height) / 2 - 11 * p + 1 * (1 - p)
                    z: 2
                    Behavior on opacity { enabled: win.page === "idle"; NumberAnimation { duration: 85 } }
                    opacity: box.showingVolume || box.showTemps ? 0 : win.page === "settings" ? (win.prior === "home" ? Math.max(0, Math.min(1, (85 - win.introTime) / 85)) : 0) : win.modal ? (win.prior === "home" || win.prior === "idle" ? Math.max(0, 1 - win.introTime / 100) : 0) : (win.prior !== "home" && win.page === "idle" ? Math.min(1, Math.max(0, (win.introTime - 15) / 60)) : 1)
                }
                Row {
                    anchors.centerIn: parent; spacing: 16
                    opacity: box.showTemps ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 100 } }
                    Repeater {
                        model: 2
                        Row {
                            required property int index
                            spacing: 7
                            Text {
                                text: index ? "󰢮" : ""
                                font.family: "Symbols Nerd Font Mono"; font.pixelSize: 18
                                color: index ? "#a6e3cb" : root.accent
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.temps[index] ?? "—"
                                font.family: root.body; font.pixelSize: 14; font.weight: Font.DemiBold
                                color: "#cdd6f4"
                            }
                        }
                    }
                }
                Item {
                    anchors.centerIn: parent
                    width: parent.width - 28
                    height: 34
                    z: 5
                    opacity: box.showingVolume ? 1 : 0
                    enabled: box.showingVolume
                    Behavior on opacity { NumberAnimation { duration: 105 } }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.audio?.muted ? "" : root.audio?.volume > .5 ? "" : ""
                        font.family: "Symbols Nerd Font Mono"
                        font.pixelSize: 16
                        color: "#cdd6f4"
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: -9
                        width: Math.max(0, parent.width - 80)
                        height: 6; radius: 3; color: "#383942"
                        Rectangle {
                            height: parent.height; radius: 3; color: root.accent
                            width: parent.width * level
                            property real level: root.audio?.muted ? 0 : Math.min(1, root.audio?.volume ?? 0)
                            Behavior on level { NumberAnimation { duration: 95; easing.type: Easing.OutCubic } }
                        }
                        MouseArea {
                            anchors.centerIn: parent; width: parent.width; height: 32
                            function adjust(x) {
                                if (!root.audio || !width) return
                                root.audio.volume = Math.min(1, Math.max(0, x / width))
                                root.audio.muted = false
                                volumeTimer.restart()
                            }
                            onPressed: e => adjust(e.x)
                            onPositionChanged: e => { if (pressed) adjust(e.x) }
                        }
                    }
                    Text {
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        text: root.audio?.muted ? "0%" : Math.round((root.audio?.volume ?? 0) * 100) + "%"
                        font.family: root.body; font.pixelSize: 13; color: "#cdd6f4"
                    }
                }
                HoverHandler {
                    id: hover
                    onHoveredChanged: {
                        if (hovered) {
                            if (!box.showingVolume && win.page === "idle" && !(win.closingPanel && win.introTime < 180))
                                win.show("home");
                        } else if (win.page === "home")
                            Qt.callLater(win.collapseIfOutside);
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                    onClicked: e => {
                        if (e.button === Qt.RightButton)
                            win.show("power");
                        else if (e.button === Qt.MiddleButton)
                            win.show("calendar");
                        else if (!win.modal)
                            win.show(e.modifiers & Qt.ShiftModifier ? "themes" : e.modifiers & Qt.ControlModifier ? "walls" : "apps");
                    }
                    onWheel: e => {
                        if (!win.modal)
                            win.go(win.workspace + (e.angleDelta.y > 0 ? -1 : 1));
                    }
                }
                Item {
                    anchors.centerIn: parent
                    width: box.width
                    height: box.height
                    clip: true
                    Item {
                        width: box.width
                        height: 150
                        anchors.centerIn: parent
                        opacity: win.page === "home" ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 115; easing.type: Easing.OutCubic } }
                        enabled: win.page === "home" && opacity > 0.7
                        Rectangle {
                            x: 26
                            y: 38
                            width: dateLabel.width + 18
                            height: 74
                            radius: 12
                            color: dateHit.containsMouse ? "#101116" : "#00101116"
                            Behavior on color {
                                ColorAnimation {
                                    duration: 85
                                }
                            }
                            Text {
                                id: dateLabel
                                x: 9
                                y: 50
                                text: Qt.formatDate(clock.date, "dddd, MMMM d")
                                font.family: root.body
                                font.pixelSize: 15
                                font.letterSpacing: -0.25
                                color: "#858b9f"
                            }
                            MouseArea {
                                id: dateHit
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.show("calendar")
                            }
                        }
                        Item {
                            x: parent.width - 284
                            y: 45
                            width: 250
                            height: 44
                            Text {
                                width: Math.min(204, Math.max(0, box.width - 424))
                                anchors.right: parent.right
                                anchors.rightMargin: 46
                                horizontalAlignment: Text.AlignRight
                                elide: Text.ElideRight
                                text: win.player?.trackTitle || "No media"
                                font.family: root.body
                                font.weight: Font.Bold
                                font.pixelSize: 13
                                color: "#cdd6f4"
                                textFormat: Text.PlainText
                            }
                            Text {
                                y: 18
                                width: Math.min(204, Math.max(0, box.width - 424))
                                anchors.right: parent.right
                                anchors.rightMargin: 46
                                horizontalAlignment: Text.AlignRight
                                elide: Text.ElideRight
                                text: win.player?.trackArtist || win.player?.identity || ""
                                font.family: root.body
                                font.pixelSize: 12
                                color: "#858b9f"
                                textFormat: Text.PlainText
                            }
                            ClippingRectangle {
                                x: 214
                                width: 36
                                height: 36
                                radius: 8
                                color: "#17191f"
                                Text {
                                    anchors.centerIn: parent
                                    text: "♫"
                                    color: root.accent
                                    font.pixelSize: 18
                                }
                                Image {
                                    anchors.fill: parent
                                    source: win.player?.trackArtUrl ?? ""
                                    sourceSize.width: 90
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.AllButtons
                                onClicked: e => {
                                    let p = win.player;
                                    if (!p)
                                        return;
                                    if (e.button === Qt.RightButton) {
                                        if (p.canGoNext)
                                            p.next();
                                    } else if (e.button === Qt.MiddleButton) {
                                        if (p.canGoPrevious)
                                            p.previous();
                                    } else if (p.canTogglePlaying)
                                        p.togglePlaying();
                                }
                            }
                            Rectangle {
                                y: 42
                                anchors.right: parent.right
                                width: Math.min(250, Math.max(0, box.width - 380))
                                height: 1
                                color: "#303039"
                                property real fraction: 0
                                Timer {
                                    interval: 500
                                    running: win.page === "home"
                                    repeat: true
                                    triggeredOnStart: true
                                    onTriggered: {
                                        let p = win.player;
                                        parent.fraction = p?.length > 0 ? Math.min(1, p.position / p.length) : 0;
                                    }
                                }
                                Rectangle {
                                    width: parent.width * parent.fraction
                                    height: 1
                                    color: root.accent
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.topMargin: -4
                                    anchors.bottomMargin: -4
                                    onClicked: e => {
                                        if (win.player?.canSeek)
                                            win.player.position = win.player.length * e.x / width;
                                    }
                                }
                            }
                        }
                        Row {
                            anchors.right: parent.right
                            anchors.rightMargin: 30
                            y: 90
                            Repeater {
                                model: 5
                                Item {
                                    required property int index
                                    property int number: Math.floor((win.workspace - 1) / 5) * 5 + index + 1
                                    property bool current: number === win.workspace
                                    property bool occupied: Hyprland.workspaces.values.some(w => w.id === number && w.toplevels.values.length > 0)
                                    width: current ? 32 : 16
                                    height: 20
                                    Behavior on width {
                                        NumberAnimation {
                                            duration: 185
                                            easing.type: Easing.OutCubic
                                        }
                                    }
                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: parent.width - 8
                                        height: parent.current ? 11 : 9
                                        Behavior on height { NumberAnimation { duration: 145; easing.type: Easing.OutCubic } }
                                        Behavior on opacity { NumberAnimation { duration: 115; easing.type: Easing.OutCubic } }
                                        radius: 6
                                        color: root.accent
                                        opacity: parent.current || dot.containsMouse ? 1 : parent.occupied ? 0.48 : 0.2
                                        layer.enabled: parent.current
                                        layer.effect: MultiEffect {
                                            shadowEnabled: true
                                            shadowBlur: 0.5
                                            shadowColor: root.accent
                                            blurMax: 10
                                        }
                                    }
                                    MouseArea {
                                        id: dot
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: win.go(parent.number)
                                    }
                                }
                            }
                        }
                    }
                    Loader {
                        id: panel
                        x: shownPage === "settings" ? Math.min(0, (parent.width - width) / 2) : (parent.width - width) / 2
                        readonly property string shownPage: win.modal ? win.page : win.closingPanel && win.introTime < 185 ? win.prior : ""
                        enabled: win.modal
                        width: (win.modal ? win.size[0] : win.lastWidth) / scale
                        height: (win.modal ? win.panelHeight : win.lastHeight) / scale
                        scale: shownPage === "settings" ? 1 : 1.07
                        source: !shownPage ? "" : shownPage === "settings" ? "Settings.qml" : shownPage === "calendar" ? "CalendarPanel.qml" : shownPage === "power" ? "PowerPanel.qml" : "Search.qml"
                        opacity: win.page === "settings" ? Math.min(1, Math.pow(Math.max(0, (win.introTime - 12) / 97), 1.15)) : win.modal ? Math.min(1, Math.max(0, (win.introTime - 26) / 65)) : Math.pow(Math.max(0, 1 - win.introTime / 115), 1.6)
                        y: height * (scale - 1) / 2
                        onLoaded: {
                            if (shownPage === "settings")
                                item.monitorName = win.modelData.name;
                            else
                                item.accent = root.accent;
                            if (item.elapsed !== undefined)
                                item.elapsed = Qt.binding(() => win.modal ? win.introTime : 185);
                            if (item.mode !== undefined)
                                item.mode = win.page;
                        }
                        Keys.onEscapePressed: win.show("idle")
                        Connections {
                            target: panel.item
                            ignoreUnknownSignals: true
                            function onDismissed() {
                                win.show("idle");
                            }
                            function onNavigate(destination) {
                                win.show(destination);
                            }
                        }
                    }
                }
            }
        }
    }
}
