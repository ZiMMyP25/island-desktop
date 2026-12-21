import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Item {
    id: root
    property color accent: "#93e0d4"
    readonly property var nodes: Pipewire.nodes.values
    readonly property var outputs: nodes.filter(n => n.isSink && !n.isStream)
    readonly property var inputs: nodes.filter(n => !n.isSink && !n.isStream && (n.audio || String(n.type).includes("Source")))
    readonly property var streams: nodes.filter(n => n.isStream && (n.isSink || String(n.type).includes("Output")))
    PwObjectTracker {
        objects: root.nodes
    }
    component Label: Text {
        color: "#cdd6f4"
        font.family: "SF Pro Text"
        font.pixelSize: 14
        font.weight: Font.Medium
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
    Flickable {
        anchors.fill: parent
        clip: true
        contentHeight: stack.height + 14
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: stack
            width: parent.width
            spacing: 8
            Repeater {
                model: [
                    {
                        name: "Output",
                        items: root.outputs
                    },
                    {
                        name: "Input",
                        items: root.inputs
                    },
                    {
                        name: "Applications",
                        items: root.streams
                    }
                ]
                delegate: Column {
                    id: section
                    required property var modelData
                    required property int index
                    width: stack.width
                    spacing: 6
                    Label {
                        x: 12
                        text: section.modelData.name
                        height: 30
                        verticalAlignment: Text.AlignVCenter
                        color: root.accent
                    }
                    Label {
                        x: 12
                        visible: !section.modelData.items.length
                        text: section.index === 2 ? "No audio playing" : "No devices"
                        color: "#85899c"
                    }
                    Repeater {
                        model: section.modelData.items
                        delegate: Rectangle {
                            id: row
                            required property var modelData
                            readonly property var audio: modelData?.audio
                            readonly property bool selected: section.index < 2 && modelData === (section.index === 0 ? Pipewire.defaultAudioSink : Pipewire.defaultAudioSource)
                            width: stack.width
                            height: 78
                            radius: 21
                            color: select.containsMouse ? "#191a20" : "#0e0e11"
                            Behavior on color { ColorAnimation { duration: 100; easing.type: Easing.OutCubic } }
                            border.color: selected ? Qt.alpha(root.accent, .45) : "#18181b"
                            Label {
                                x: 16
                                y: 12
                                width: parent.width - 97
                                text: row.modelData?.name?.startsWith("island_hdmi_") ? "Monitor · " + (1 + Number(row.modelData.name.split("_").pop())) :
                                      row.modelData?.description || row.modelData?.nickname || row.modelData?.name || ""
                                color: row.selected ? root.accent : "#cdd6f4"
                            }
                            Label {
                                anchors.right: parent.right
                                anchors.rightMargin: 16
                                y: 12
                                text: (row.selected ? "✓  " : "") + Math.round((row.audio?.volume ?? 0) * 100) + "%"
                                font.pixelSize: 13
                            }
                            MouseArea {
                                id: select
                                width: parent.width
                                height: 36
                                hoverEnabled: true
                                enabled: section.index !== 2
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Quickshell.execDetached(["omarchy-audio-" + (section.index === 0 ? "output" : "input") + "-set-default", String(row.modelData.id), row.modelData.name])
                            }
                            Symbol {
                                x: 16
                                y: 43
                                glyph: row.audio?.muted ? "muted" : "speaker"
                                ink: row.audio?.muted ? "#ee8589" : root.accent
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    onClicked: if (row.audio)
                                        row.audio.muted = !row.audio.muted
                                }
                            }
                            Rectangle {
                                x: 48
                                y: 44
                                width: parent.width - 64
                                height: 18
                                radius: 9
                                color: "#030304"
                                Rectangle {
                                    width: Math.min(1, row.audio?.volume ?? 0) * parent.width
                                    Behavior on width { enabled: !levelDrag.pressed; NumberAnimation { duration: 115; easing.type: Easing.OutCubic } }
                                    height: 18
                                    radius: 9
                                    color: root.accent
                                    opacity: row.audio?.muted ? .35 : 1
                                }
                                MouseArea {
                                    id: levelDrag
                                    anchors.fill: parent
                                    function adjust(px) {
                                        if (row.audio)
                                            row.audio.volume = Math.max(0, Math.min(1, px / width));
                                    }
                                    onPressed: e => adjust(e.x)
                                    onPositionChanged: e => {
                                        if (pressed)
                                            adjust(e.x);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
