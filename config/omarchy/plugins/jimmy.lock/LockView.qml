import QtQuick
import QtQuick.Effects
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
  id: root

  property string backgroundPath: ""
  property string videoPosterPath: ""
  property int backgroundVersion: 0
  property string backgroundVersionPrefix: "v"
  property size wallpaperDecodeSize: Qt.size(0, 0)
  property bool fingerprintConfigured: false
  property bool fingerprintUnavailable: false
  property bool authenticatingPassword: false
  property string failureMessage: ""
  property int failedAttempts: 0
  property bool inputEnabled: true
  property bool loadBackground: true
  property string passwordText: ""
  property bool syncingPasswordText: false
  property bool viewReady: false

  readonly property string placeholderText: Commons.I18n.t("lock.enterPassword")
  readonly property int fieldHeight: 34
  readonly property int fieldFontSize: 14
  readonly property real dotPitch: 13
  readonly property int dotCount: Math.min(128, passwordInput.text.length)
  readonly property real fieldWidth: Math.min( Math.max(46, width - 32),
    (passwordText.length && !authenticatingPassword
      ? Math.min(420, 33 + fingerprintReserve * 2 + dotCount * dotPitch)
      : 184 + fingerprintReserve * 2))
  // Space to keep clear on each side of the field for the fingerprint icon
  // (icon width plus a gap) so the centered dots never run under it.
  readonly property real fingerprintReserve: fingerprintConfigured ? Math.round(fingerprintIcon.implicitWidth + 12) : 0
  readonly property bool errorState: failureMessage.length > 0
  property bool opened: false
  readonly property bool expanded: !exiting && !errorState && !authenticatingPassword && (opened || dotCount > 0)
  property real reveal: expanded ? 1 : 0
  Behavior on reveal {
    NumberAnimation {
      duration: Style.duration(380)
      easing.type: Easing.BezierSpline
      easing.bezierCurve: [0.32, 0, 0.12, 1, 1, 1]
    }
  }
  property real contentReveal: exiting ? 0 : Math.max(0, (reveal - 0.38) / 0.62)
  Behavior on contentReveal { enabled: root.exiting; NumberAnimation { duration: Style.duration(120) } }
  onInputEnabledChanged: {
    if (inputEnabled) Qt.callLater(forcePasswordFocus)
    else if (!exiting) opened = false
  }

  // A video wallpaper shows its still poster: nothing plays behind the lock.
  readonly property bool video: Util.isVideoPath(root.backgroundPath)

  property int wakeSequence: 0
  property date now: new Date()
  property real progress: 0

  property bool exiting: false
  onExitingChanged: {
    if (exiting) {
      entrance.stop()
      progress = 1
      departure.restart()
    } else {
      departure.stop()
      shackleOpen = 0
      Qt.callLater(restoreClock)
    }
  }

  function restoreClock() {
    if (loadBackground && !exiting) progress = 1
  }

  property real shackleOpen: 0
  SequentialAnimation {
    id: departure
    // Keep the success cue ahead of the clock within Service's exit delay.
    NumberAnimation {
      target: root
      property: "shackleOpen"
      to: 1
      duration: Style.duration(165)
      easing.type: Easing.OutCubic
    }
    PauseAnimation { duration: Style.duration(55) }
    NumberAnimation {
      target: root
      property: "progress"
      to: 0
      duration: Style.duration(380)
      easing.type: Easing.BezierSpline
      easing.bezierCurve: [0.88, 0, 0.68, 1, 1, 1]
    }
  }

  function playEntrance() {
    if (exiting) return
    refreshClock()
    entrance.stop()
    if (Style.reduceMotion || passwordText.length || authenticatingPassword || errorState)
      progress = 1
    else
      entrance.start()
  }

  NumberAnimation {
    id: entrance
    target: root
    property: "progress"
    from: 0
    to: 1
    duration: Style.duration(380)
    easing.type: Easing.BezierSpline
    easing.bezierCurve: [0.32, 0, 0.12, 1, 1, 1]
  }

  // Schedule from wall time so timer drift never accumulates.
  function refreshClock() {
    now = new Date()
    if (visible && loadBackground) {
      minuteTick.interval = 60000 - (now.getTime() % 60000)
      minuteTick.restart()
    }
  }

  Timer {
    id: minuteTick
    objectName: "minuteTick"
    onTriggered: root.refreshClock()
  }

  onVisibleChanged: {
    if (!visible) minuteTick.stop()
    else if (viewReady && loadBackground) refreshClock()
  }
  onLoadBackgroundChanged: {
    if (!loadBackground) minuteTick.stop()
    else if (viewReady) playEntrance()
  }
  onWakeSequenceChanged: if (viewReady && loadBackground) playEntrance()

  signal submitPassword(string password)
  signal passwordTextEdited(string password)
  signal clearFailureRequested()
  signal wakeRequested()

  function forcePasswordFocus() {
    passwordInput.forceActiveFocus()
  }

  function clearPassword() {
    passwordTextEdited("")
  }

  // Waking a DPMS-blanked display can stall the compositor for seconds while
  // the monitor modesets, so the wake key's release arrives late and client-side
  // key repeat floods the field with that character. A held key has no business
  // typing a password; only holding Backspace/Delete to clear stays useful.
  function dropsAutoRepeat(key) {
    return key !== Qt.Key_Backspace && key !== Qt.Key_Delete
  }

  function syncPasswordText() {
    if (passwordInput.text === passwordText) return
    syncingPasswordText = true
    passwordInput.text = passwordText
    syncingPasswordText = false
  }

  // The field loses focus while a password is checked (it is disabled then),
  // and forcing focus onto it would not stick until the check ends.
  function restorePasswordFocus() {
    if (inputEnabled && passwordInput.enabled && !passwordInput.activeFocus) forcePasswordFocus()
  }

  onPasswordTextChanged: syncPasswordText()
  property real failureTint: 0
  NumberAnimation {
    id: fadeFailure
    target: root
    property: "failureTint"
    to: 0
    duration: Style.duration(320)
    easing.type: Easing.InOutSine
  }
  Timer {
    id: reducedMotionReset
    interval: 500
    onTriggered: root.failureTint = 0
  }
  onErrorStateChanged: {
    if (!viewReady) return
    fadeFailure.stop()
    reducedMotionReset.stop()
    failureTint = errorState ? 1 : 0
    shakeAnimation.stop()
    shakeTransform.x = 0
    if (errorState) {
      opened = false
      if (!Style.reduceMotion) {
        shakeTransform.x = -8
        shakeAnimation.start()
      } else reducedMotionReset.restart()
    }
  }

  // A VT switch, which the NVIDIA driver forces around every suspend, takes the
  // keyboard away and Qt drops the field's focus with it. Nothing gives it back
  // when the keyboard returns, so typing went nowhere until the field was clicked.
  Window.onActiveFocusItemChanged: Qt.callLater(restorePasswordFocus)
  Component.onCompleted: {
    viewReady = true
    if (loadBackground) playEntrance()
    syncPasswordText()
    if (inputEnabled) Qt.callLater(forcePasswordFocus)
  }

  Rectangle {
    anchors.fill: parent
    color: Commons.Color.background

    BackgroundMedia {
      id: wallpaper
      objectName: "lockWallpaper"
      anchors.fill: parent
      path: root.loadBackground ? (root.video ? root.videoPosterPath : root.backgroundPath) : ""
      version: root.backgroundVersion
      versionPrefix: root.backgroundVersionPrefix
      // Decode only once sized, at the lock's own size: an unsized first
      // request decoded the file at its native resolution, then again once
      // sized. That size is what the lock service keeps decoded ahead of the
      // lock, so the first frame has the wallpaper.
      cached: true
      constrainDecode: true
      decodeSize: root.wallpaperDecodeSize.width > 0 && root.wallpaperDecodeSize.height > 0
        ? root.wallpaperDecodeSize
        : Qt.size(width, height)
    }

    Rectangle {
      anchors.fill: parent
      color: "black"
      opacity: 0.32 * root.progress
    }

    FontLoader { id: rounded; source: "Nunito.ttf" }

    Text {
      id: timeLabel
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.verticalCenter: parent.verticalCenter
      anchors.verticalCenterOffset: (12 - parent.height / 2) * (1 - root.progress)
      text: Qt.formatTime(root.now, "HH:mm")
      color: "white"
      layer.enabled: glass.visible
      visible: !glass.visible
      font.family: rounded.status === FontLoader.Ready ? rounded.name : "Inter"
      font.weight: Font.Black
      font.variableAxes: ({ "wght": 1000 })
      font.pixelSize: Math.max(16, Math.round(0.75 * Math.min(parent.height * 0.265, parent.width * 0.29)))
      renderType: Text.CurveRendering
      scale: root.progress + (1 - root.progress) * 16 / font.pixelSize
    }

    // A low resolution wallpaper texture softens detail inside the numerals.
    ShaderEffectSource {
      id: backdropTexture
      sourceItem: wallpaper.ready && root.loadBackground ? wallpaper : null
      textureSize: Qt.size(64, Math.max(1, Math.round(64 * root.height / Math.max(1, root.width))))
      smooth: true
      visible: false
    }

    ShaderEffect {
      id: glass
      anchors.centerIn: timeLabel
      width: timeLabel.width
      height: timeLabel.height
      scale: timeLabel.scale
      visible: wallpaper.ready && root.loadBackground && status !== ShaderEffect.Error
      property variant glyphs: timeLabel
      property variant backdrop: backdropTexture
      property vector4d region: {
        const w = width * scale / Math.max(1, root.width)
        const h = height * scale / Math.max(1, root.height)
        const center = (timeLabel.y + height / 2) / Math.max(1, root.height)
        return Qt.vector4d((1 - w) / 2, center - h / 2, w, h)
      }
      fragmentShader: Qt.resolvedUrl("clock.frag.qsb")
      opacity: 0.96
    }

    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      onClicked: { root.opened = false; root.wakeRequested(); root.forcePasswordFocus() }
      onPositionChanged: root.wakeRequested()
    }

    RectangularShadow {
      anchors.fill: inputField
      scale: inputField.scale
      opacity: inputField.opacity
      radius: inputField.radius
      color: "#52000000"
      blur: 12
      offset: Qt.vector2d(0, 3)
      transform: Translate { x: shakeTransform.x }
    }

    BorderSurface {
      id: inputField
      scale: 0.75
      objectName: "passwordPill"
      width: root.exiting || root.errorState ? 46 : animatedWidth
      property real animatedWidth: root.expanded ? root.fieldWidth : 46
      height: root.fieldHeight
      Behavior on animatedWidth {
        enabled: !root.errorState && !root.exiting
        NumberAnimation {
          duration: Style.duration(185)
          easing.type: Easing.OutCubic
        }
      }
      anchors.horizontalCenter: parent.horizontalCenter
      y: Math.max(16, parent.height * 0.045) - 18 * (1 - opacity)
      opacity: root.exiting ? Math.max(0, (root.progress - 0.76) / 0.24) : root.passwordText.length || root.errorState || root.authenticatingPassword ? 1 : Math.max(0, (root.progress - 0.55) / 0.45)
      color: Commons.Color.lock.background
      Item {
        id: lockIcon
        objectName: "lockIcon"
        anchors.centerIn: parent
        width: 18
        height: 20
        readonly property color normal: Commons.Color.lock.text
        readonly property color color: root.exiting ? "#62e69a"
          : Qt.rgba(normal.r + (1 - normal.r) * root.failureTint,
                    normal.g + (87 / 255 - normal.g) * root.failureTint,
                    normal.b + (95 / 255 - normal.b) * root.failureTint,
                    normal.a + (1 - normal.a) * root.failureTint)
        opacity: root.exiting || root.errorState || root.authenticatingPassword ? 1 : idleOpacity
        property real idleOpacity: root.expanded || masks.count ? 0 : 1
        Behavior on idleOpacity {
          enabled: !root.expanded && !root.errorState && !root.exiting
          NumberAnimation { duration: Style.duration(110); easing.type: Easing.OutCubic }
        }
        scale: (0.65 + 0.35 * opacity) * (1 + 0.12 * (root.exiting ? 1 : root.failureTint))

        // Lift and pivot the bow around its left leg.
        Item {
          x: 4
          y: 2 - 1.5 * root.shackleOpen
          width: 10
          height: 9
          transformOrigin: Item.BottomLeft
          rotation: -23 * root.shackleOpen
          clip: true
          Rectangle {
            width: parent.width
            height: 15
            radius: 5
            color: "transparent"
            border.width: 2
            border.color: lockIcon.color
            antialiasing: true
          }
        }
        Rectangle {
          x: 2
          y: 9
          width: 14
          height: 10
          radius: 2.5
          color: lockIcon.color
          Rectangle {
            anchors.centerIn: parent
            width: 2.5
            height: 4
            radius: 1.25
            color: inputField.color
          }
        }
      }

      MouseArea {
        anchors.fill: parent
        z: 1
        enabled: !root.expanded && root.inputEnabled && !root.authenticatingPassword
        onClicked: {
          if (root.errorState) root.clearFailureRequested()
          root.opened = true
          root.forcePasswordFocus()
          root.wakeRequested()
        }
      }
      radius: height / 2
      clip: true

      transform: Translate {
        id: shakeTransform
        objectName: "lockShake"

        // A head shaking no: an immediate kick followed by a short rebound.
        SequentialAnimation on x {
          id: shakeAnimation
          onFinished: if (root.errorState) fadeFailure.restart()
          running: false
          NumberAnimation { to: -12; duration: Style.duration(20); easing.type: Easing.OutQuad }
          NumberAnimation { to: 10; duration: Style.duration(44); easing.type: Easing.InOutSine }
          NumberAnimation { to: -7; duration: Style.duration(40); easing.type: Easing.InOutSine }
          NumberAnimation { to: 4; duration: Style.duration(36); easing.type: Easing.InOutSine }
          NumberAnimation { to: 0; duration: Style.duration(40); easing.type: Easing.OutQuad }
        }
      }

      TextInput {
        id: passwordInput
        // Keep Qt's masked input and focus handling. Only the count is rendered below.
        opacity: 0
        anchors.fill: parent
        anchors.topMargin: inputField.borderTop
        // Reserve the fingerprint icon's width on both sides so the centered
        // dots stay symmetric and never slide under the icon as they grow.
        anchors.rightMargin: Math.min(inputField.width / 2, 18 + root.fingerprintReserve)
        anchors.bottomMargin: inputField.borderBottom
        anchors.leftMargin: anchors.rightMargin
        verticalAlignment: TextInput.AlignVCenter
        horizontalAlignment: TextInput.AlignHCenter
        activeFocusOnPress: true
        clip: true
        enabled: root.inputEnabled && !root.authenticatingPassword
        readOnly: root.authenticatingPassword
        echoMode: TextInput.Password
        passwordCharacter: "\u25CF"
        passwordMaskDelay: 0
        color: Commons.Color.lock.text
        selectionColor: Commons.Color.lock.selection
        selectedTextColor: Commons.Color.lock.text
        font.family: Style.font.family
        font.pixelSize: root.fieldFontSize
        cursorVisible: false

        onTextChanged: {
          if (!text.length) root.opened = false
          if (!root.syncingPasswordText) root.passwordTextEdited(text)
          if (text.length > 0) {
            root.opened = true
            // Keys already wake on press. Keep independent edits (e.g. IME)
            // responsive without replaying a wake on each mirrored screen.
            if (!root.syncingPasswordText && !keyWakeSent) root.wakeRequested()
          }
          if (text.length > 0 && root.failureMessage.length > 0) root.clearFailureRequested()
        }

        onAccepted: {
          var submitted = root.passwordText
          root.passwordTextEdited("")
          if (submitted.length > 0) root.submitPassword(submitted)
        }

        property bool keyWakeSent: false
        function resetKeyWake() { keyWakeSent = false }
        Keys.onPressed: function(event) {
          keyWakeSent = true
          Qt.callLater(resetKeyWake)
          root.wakeRequested()
          if (event.isAutoRepeat && root.dropsAutoRepeat(event.key)) {
            event.accepted = true
            return
          }
          if (event.key === Qt.Key_Escape || (event.modifiers & Qt.ControlModifier && event.key === Qt.Key_U)) {
            root.opened = false
            root.passwordTextEdited("")
            event.accepted = true
          }
        }
      }

      Item {
        id: maskRow
        anchors.centerIn: parent
        height: parent.height
        opacity: root.errorState || root.exiting || root.authenticatingPassword ? 0 : 1
        // Follow the moving centre separately from the pill's outer edges.
        property real slotsUsed: Math.max(1, root.dotCount)
        Behavior on slotsUsed {
          enabled: root.dotCount > 0
          NumberAnimation { duration: Style.duration(145); easing.type: Easing.OutCubic }
        }
        readonly property real pitch: Math.min(root.dotPitch,
          Math.max(1, (parent.width - 16 - 2 * root.fingerprintReserve) / slotsUsed))
        // Incremental updates preserve existing delegates and their animation state.
        ListModel { id: masks }
        property int desired: root.dotCount
        // Keep departing dots alive for their reverse transition. Retyping
        // during the fade reuses the same delegate at its current scale.
        Timer {
          id: trimMasks
          interval: Style.duration(115) + 16
          onTriggered: {
            if (masks.count > maskRow.desired)
              masks.remove(maskRow.desired, masks.count - maskRow.desired)
          }
        }
        function syncMasks() {
          trimMasks.stop()
          if (masks.count > desired) {
            if (Style.reduceMotion) masks.remove(desired, masks.count - desired)
            else trimMasks.restart()
          }
          while (masks.count < desired) masks.append({ slot: masks.count })
        }
        onDesiredChanged: syncMasks()
        Component.onCompleted: syncMasks()
        Repeater {
          model: masks
          Rectangle {
            required property int index
            objectName: "maskDot" + index
            anchors.verticalCenter: parent.verticalCenter
            x: (index - (maskRow.slotsUsed - 1) / 2) * maskRow.pitch - width / 2
            width: Math.min(7, maskRow.pitch * 0.55)
            height: width
            radius: width / 2
            color: Commons.Color.lock.text
            property bool ready: false
            Component.onCompleted: ready = true
            readonly property bool leaving: index >= maskRow.desired
            property real arrival: ready && !leaving ? 1 : 0
            opacity: arrival
            scale: 0.26 + 0.74 * arrival
            Behavior on arrival {
              NumberAnimation {
                duration: Style.duration(115)
                easing.type: leaving ? Easing.InCubic : Easing.OutCubic
              }
            }
          }
        }
      }

      Text {
        textFormat: Text.PlainText
        anchors.fill: passwordInput
        opacity: root.contentReveal
        scale: 0.55 + 0.45 * opacity
        transform: Translate { y: -10 * (1 - root.contentReveal) }
        text: root.placeholderText
        visible: root.expanded && !root.dotCount
        color: Commons.Color.lock.placeholder
        font.family: Style.font.family
        font.pixelSize: root.fieldFontSize
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
      }

      // Fingerprint hint pinned inside the field's right edge when a sensor is
      // enrolled, so the user knows they can touch to unlock instead of typing.
      // Matches hyprlock, which draws its fingerprint icon in the same spot.
      // A reader the shell cannot reach crosses out rather than disappears, so
      // it stops inviting touches that can never unlock.
      Text {
        id: fingerprintIcon
        opacity: root.contentReveal
        objectName: "fingerprintIndicator"
        textFormat: Text.PlainText
        anchors.right: parent.right
        anchors.rightMargin: inputField.borderRight + 18
        anchors.verticalCenter: parent.verticalCenter
        visible: root.fingerprintConfigured
        text: root.fingerprintUnavailable ? "󰺱" : "󰈷"
        color: root.fingerprintUnavailable ? Commons.Color.lock.textError : Commons.Color.lock.placeholder
        font.family: Style.font.family
        font.pixelSize: Math.round(root.fieldFontSize * 1.1)
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
      }
    }

    // The crossed-out icon has no meaning to a user who has never seen it — it
    // is not intuitive that it signals a broken reader — so the words carry the
    // explanation and the icon only reinforces it.
    Text {
      objectName: "fingerprintUnavailableNotice"
      opacity: inputField.opacity * root.contentReveal
      textFormat: Text.PlainText
      anchors.top: inputField.bottom
      anchors.topMargin: 18
      anchors.horizontalCenter: inputField.horizontalCenter
      visible: root.fingerprintConfigured && root.fingerprintUnavailable
      text: Commons.I18n.t("lock.fingerprintUnavailable")
      color: Commons.Color.lock.textError
      font.family: Style.font.family
      font.pixelSize: Style.font.heading
      font.italic: true
      horizontalAlignment: Text.AlignHCenter
    }
  }
}
