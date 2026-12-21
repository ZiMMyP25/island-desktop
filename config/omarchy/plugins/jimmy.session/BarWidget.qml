import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "jimmy.session"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight
  property bool popupOpen: false
  readonly property bool opened: popupOpen
  function open() { popupOpen = true }
  property int pending: -1
  readonly property var actions: [
    { label: "Shutdown", icon: "󰐥", command: "omarchy-system shutdown" },
    { label: "Restart", icon: "󰜉", command: "omarchy-system reboot" },
    { label: "Lock", icon: "󰌾", command: "omarchy-system-lock" },
    { label: "Log out", icon: "󰍃", command: "omarchy-system logout" }
  ]

  function close() {
    popupOpen = false
    pending = -1
    reset.stop()
  }

  function choose(i) {
    if (!popupOpen || i < 0 || i >= actions.length) return
    if (i !== 2 && pending !== i) {
      pending = i
      reset.restart()
      return
    }
    close()
    bar.run(actions[i].command)
  }

  Timer {
    id: reset
    interval: 4000
    onTriggered: root.pending = -1
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰐥"
    centerFigures: false
    active: root.popupOpen
    activeColor: Commons.Color.accent
    tooltipText: "Power"
    onPressed: function(button) {
      if (button !== Qt.LeftButton) return
      if (root.popupOpen) root.close()
      else root.popupOpen = true
    }
  }

  KeyboardPanel {
    id: popup
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.popupOpen
    padding: Style.space(6)
    margin: Style.space(6)
    borderSpec: Border.flat(Qt.alpha(Commons.Color.accent, 0.42), 1)
    contentWidth: fittedContentWidth(Style.space(184))
    contentHeight: fittedContentHeight(list.implicitHeight)

    focusTarget: menu
    Item {
      id: menu
      focus: true
      Keys.onEscapePressed: root.close()
      anchors.fill: parent
      clip: true
      Column {
        id: list
        width: parent.width
        spacing: Style.space(2)
        Repeater {
          model: root.actions
          Rectangle {
            id: row
            required property var modelData
            required property int index
            readonly property bool armed: root.pending === index
            readonly property color tone: armed ? Commons.Color.urgent : Commons.Color.accent
            width: list.width
            height: Style.space(36)
            radius: Math.min(Style.cornerRadius, height / 3)
            color: Qt.alpha(tone, armed ? 0.19 : click.containsMouse ? 0.13 : 0)
            Behavior on color { ColorAnimation { duration: Style.duration(95) } }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              x: Style.space(9)
              width: Style.space(22)
              horizontalAlignment: Text.AlignHCenter
              textFormat: Text.PlainText
              text: row.modelData.icon
              font.family: Style.font.family
              font.pixelSize: Style.font.subtitle
              color: row.tone
            }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              x: Style.space(40)
              width: parent.width - x - Style.space(5)
              textFormat: Text.PlainText
              text: row.armed ? row.modelData.label + "?" : row.modelData.label
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              color: Commons.Color.popups.text
            }
            MouseArea {
              id: click
              anchors.fill: parent
              hoverEnabled: true
              enabled: root.popupOpen
              cursorShape: Qt.PointingHandCursor
              onClicked: root.choose(row.index)
            }
          }
        }
      }
    }
  }
}
