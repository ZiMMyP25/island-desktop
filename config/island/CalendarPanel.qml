import QtQuick

Item {
    id: root
    property color accent: "#7aa2f7"
    signal dismissed
    property date today: new Date()
    property date cursor: today
    readonly property date first: new Date(cursor.getFullYear(), cursor.getMonth(), 1, 12)
    readonly property int offset: (first.getDay() + 6) % 7
    focus: true
    function shift(n) {
        let y = cursor.getFullYear(), m = cursor.getMonth() + n;
        cursor = new Date(y, m, Math.min(cursor.getDate(), new Date(y, m + 1, 0).getDate()), 12);
    }
    function same(a, b) {
        return a.toDateString() === b.toDateString();
    }
    function reset() {
        today = new Date();
        cursor = today;
    }
    onVisibleChanged: if (visible)
        reset()
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Escape)
            dismissed();
        else if (e.key === Qt.Key_Home)
            reset();
        else if (e.key === Qt.Key_PageUp || e.key === Qt.Key_PageDown)
            shift(e.key === Qt.Key_PageUp ? -1 : 1);
        else {
            let n = e.key === Qt.Key_Left ? -1 : e.key === Qt.Key_Right ? 1 : e.key === Qt.Key_Up ? -7 : e.key === Qt.Key_Down ? 7 : 0;
            if (!n)
                return;
            cursor = new Date(cursor.getFullYear(), cursor.getMonth(), cursor.getDate() + n, 12);
        }
        e.accepted = true;
    }
    WheelHandler {
        onWheel: event => root.shift(event.angleDelta.y > 0 ? -1 : 1)
    }
    component Label: Text {
        font.family: "SF Pro Text, SF Compact Display, SF Pro Display"
        font.pixelSize: 11
        font.weight: Font.Medium
        color: "#cdd6f4"
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    Label {
        y: 15
        width: parent.width
        height: 28
        text: Qt.formatDate(root.cursor, "MMMM yyyy")
        font.pixelSize: 13
        font.weight: Font.Bold
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.reset()
        }
    }
    Repeater {
        model: 2
        Rectangle {
            required property int index
            x: index ? root.width - 43 : 15
            y: 15
            width: 28
            height: 28
            radius: 14
            color: arrow.containsMouse ? "#272934" : "#101114"
            Behavior on color { ColorAnimation { duration: 100; easing.type: Easing.OutCubic } }
            Label {
                anchors.centerIn: parent
                text: index ? "→" : "←"
                font.pixelSize: 15
                font.bold: true
            }
            MouseArea {
                id: arrow
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.shift(index ? 1 : -1)
            }
        }
    }
    Grid {
        x: 15
        y: 43
        columns: 7
        Repeater {
            model: 49
            Item {
                required property int index
                width: (root.width - 30) / 7
                height: (root.height - 58) / 7
                readonly property date day: new Date(root.first.getFullYear(), root.first.getMonth(), index - 6 - root.offset, 12)
                readonly property bool current: index >= 7 && root.same(day, root.today)
                Rectangle {
                    anchors.centerIn: parent
                    width: 26
                    height: 26
                    radius: 13
                    color: parent.current ? root.accent : hit.containsMouse ? "#20232b" : "transparent"
                    Behavior on color { ColorAnimation { duration: 100; easing.type: Easing.OutCubic } }
                    border.width: parent.index >= 7 && root.same(parent.day, root.cursor) && !parent.current ? 1 : 0
                    border.color: root.accent
                }
                Label {
                    anchors.fill: parent
                    text: parent.index < 7 ? "MTWTFSS"[parent.index] : parent.day.getDate()
                    color: parent.current ? "#000000" : parent.index < 7 || parent.day.getMonth() !== root.cursor.getMonth() ? "#80879a" : "#cdd6f4"
                    font.weight: parent.current ? Font.Bold : Font.Medium
                }
                MouseArea {
                    id: hit
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: parent.index >= 7
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.cursor = parent.day
                }
            }
        }
    }
}
