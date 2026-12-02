import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// KoDansu: Konata dancing on the desktop, as an Omarchy shell service.
//
// One small transparent layer-shell surface sits above normal windows. Drag it
// with the left button, scroll to resize, Shift+scroll to change speed, and
// right-click for the menu. Where she stands, how big she is and whether she
// is shown are saved to $XDG_STATE_HOME/kodansu.json.
//
// IPC (omarchy-shell kodansu <fn>): toggle, show, hide, here, reset.
Item {
  id: root

  property var shell: null
  property var manifest: null

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // The frames are 307x219; 117 of them make one loop of the dance.
  readonly property int baseWidth: 307
  readonly property int baseHeight: 219
  readonly property int frameCount: 117
  readonly property real minScale: 0.5
  readonly property real maxScale: 2.0
  readonly property int minFps: 4
  readonly property int maxFps: 30
  readonly property int defaultFps: 12
  readonly property int edgeGap: 40

  readonly property string home: Quickshell.env("HOME") || ""
  readonly property string statePath: (Quickshell.env("XDG_STATE_HOME") || home + "/.local/state") + "/kodansu.json"

  // Saved state. x and y are the window's top-left corner on its screen, in
  // logical pixels; -1 means "the default bottom-right corner".
  property bool loaded: false
  property bool shown: true
  property string screenName: ""
  property real posX: -1
  property real posY: -1
  property real sizeScale: 1.0
  property int fps: defaultFps

  readonly property var targetScreen: {
    var screens = Quickshell.screens
    for (var i = 0; i < screens.length; i++) {
      if (screens[i].name === root.screenName) return screens[i]
    }
    return focusedScreen()
  }

  function focusedScreen() {
    var monitor = Hyprland.focusedMonitor
    var name = monitor ? String(monitor.name || "") : ""
    for (var i = 0; i < Quickshell.screens.length; i++) {
      if (Quickshell.screens[i].name === name) return Quickshell.screens[i]
    }
    return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
  }

  function clamp(value, low, high) {
    return Math.max(low, Math.min(high, value))
  }

  function loadState(text) {
    var data = {}
    try { data = JSON.parse(text || "{}") || {} } catch (e) { data = {} }
    root.shown = data.shown !== false
    root.screenName = typeof data.screen === "string" ? data.screen.slice(0, 64) : ""
    root.posX = typeof data.x === "number" && isFinite(data.x) ? data.x : -1
    root.posY = typeof data.y === "number" && isFinite(data.y) ? data.y : -1
    root.sizeScale = typeof data.scale === "number" && isFinite(data.scale) ? clamp(data.scale, minScale, maxScale) : 1.0
    root.fps = typeof data.fps === "number" && isFinite(data.fps) ? Math.round(clamp(data.fps, minFps, maxFps)) : defaultFps
    root.loaded = true
  }

  function saveState() {
    if (!root.loaded) return
    saveTimer.restart()
  }

  Timer {
    id: saveTimer
    interval: 400
    onTriggered: stateFile.setText(JSON.stringify({
      shown: root.shown,
      screen: root.screenName,
      x: Math.round(root.posX),
      y: Math.round(root.posY),
      scale: Math.round(root.sizeScale * 100) / 100,
      fps: root.fps
    }, null, 2) + "\n")
  }

  FileView {
    id: stateFile
    path: root.statePath
    atomicWrites: true
    printErrors: false
    onLoaded: root.loadState(text())
    onLoadFailed: root.loadState("{}")
  }

  function toggle() { root.shown = !root.shown; saveState() }
  function show() { root.shown = true; saveState() }
  function hide() { root.shown = false; saveState() }

  // Bring her to the monitor in focus, keeping her spot if it fits there.
  function here() {
    var screen = focusedScreen()
    if (screen) root.screenName = screen.name
    root.shown = true
    saveState()
  }

  // Resize around her centre, so the bar slider doesn't walk her off.
  function setScale(value) {
    var next = clamp(Math.round(value * 100) / 100, minScale, maxScale)
    if (next === root.sizeScale) return
    var oldW = window.implicitWidth, oldH = window.implicitHeight
    var cx = window.effectiveX + oldW / 2, cy = window.effectiveY + oldH / 2
    root.sizeScale = next
    root.posX = cx - (Math.round(baseWidth * next) + window.pad * 2) / 2
    root.posY = cy - (Math.round(baseHeight * next) + window.pad * 2) / 2
    saveState()
  }

  function setFps(value) {
    root.fps = Math.round(clamp(value, minFps, maxFps))
    saveState()
  }

  function reset() {
    var screen = focusedScreen()
    root.screenName = screen ? screen.name : ""
    root.posX = -1
    root.posY = -1
    root.sizeScale = 1.0
    root.fps = defaultFps
    root.shown = true
    saveState()
  }

  // The current animation frame, shared with the bar widget's mini Konata.
  property int frame: 0

  function frameUrl(index) {
    return Qt.resolvedUrl("frames/" + ("00" + index).slice(-3) + ".png")
  }

  Timer {
    interval: Math.round(1000 / root.fps)
    repeat: true
    running: window.visible
    onTriggered: root.frame = (root.frame + 1) % root.frameCount
  }

  ShellIpc {
    target: "kodansu"

    function toggle(): void { root.toggle() }
    function show(): void { root.show() }
    function hide(): void { root.hide() }
    function here(): void { root.here() }
    function reset(): void { root.reset() }
  }

  PanelWindow {
    id: window

    screen: root.targetScreen
    visible: root.loaded && root.shown && !!root.targetScreen

    readonly property int spriteWidth: Math.round(root.baseWidth * root.sizeScale)
    readonly property int spriteHeight: Math.round(root.baseHeight * root.sizeScale)
    readonly property int screenWidth: screen ? screen.width : 1920
    readonly property int screenHeight: screen ? screen.height : 1080
    // Room for the shadow and hover glow around the sprite.
    readonly property int pad: 8

    implicitWidth: spriteWidth + pad * 2
    implicitHeight: spriteHeight + pad * 2

    readonly property real defaultX: screenWidth - implicitWidth - root.edgeGap
    readonly property real defaultY: screenHeight - implicitHeight - root.edgeGap
    readonly property real effectiveX: root.clamp(root.posX < 0 ? defaultX : root.posX, 0, Math.max(0, screenWidth - implicitWidth))
    readonly property real effectiveY: root.clamp(root.posY < 0 ? defaultY : root.posY, 0, Math.max(0, screenHeight - implicitHeight))

    anchors.top: true
    anchors.left: true
    margins.left: Math.round(effectiveX)
    margins.top: Math.round(effectiveY)

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "kodansu"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    property bool hovered: mouse.containsMouse || menu.visible || about.visible

    Image {
      id: sprite
      x: window.pad
      y: window.pad
      width: window.spriteWidth
      height: window.spriteHeight
      source: root.frameUrl(root.frame)
      // Frames are small PNGs; decoding the next one each tick is cheaper than
      // holding all 117 decoded frames in memory.
      cache: false
      asynchronous: false
      smooth: true
      mipmap: true
      fillMode: Image.PreserveAspectFit
      visible: false
    }

    // Soft drop shadow normally, a white glow while hovered.
    MultiEffect {
      source: sprite
      anchors.fill: sprite
      shadowEnabled: true
      shadowColor: window.hovered ? Qt.rgba(1, 1, 1, 0.95) : Qt.rgba(0, 0, 0, 0.55)
      shadowBlur: window.hovered ? 0.35 : 0.15
      shadowHorizontalOffset: window.hovered ? 0 : 2
      shadowVerticalOffset: window.hovered ? 0 : 2
      shadowScale: window.hovered ? 1.015 : 1.0
      Behavior on shadowBlur { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
    }

    MouseArea {
      id: mouse
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      cursorShape: pressedButtons & Qt.LeftButton ? Qt.ClosedHandCursor : Qt.OpenHandCursor

      // The window moves under the pointer while dragging, so the pointer
      // keeps returning to the spot it grabbed; each move is the offset from
      // that spot.
      property real grabX: 0
      property real grabY: 0
      property bool dragged: false

      onPressed: function(event) {
        if (event.button === Qt.RightButton) {
          about.visible = false
          menu.openAt(event.x, event.y)
          return
        }
        menu.visible = false
        grabX = event.x
        grabY = event.y
        dragged = false
      }

      onPositionChanged: function(event) {
        if (!(pressedButtons & Qt.LeftButton)) return
        var dx = event.x - grabX
        var dy = event.y - grabY
        if (!dragged && Math.abs(dx) + Math.abs(dy) < 3) return
        dragged = true
        root.posX = root.clamp(window.effectiveX + dx, 0, window.screenWidth - window.implicitWidth)
        root.posY = root.clamp(window.effectiveY + dy, 0, window.screenHeight - window.implicitHeight)
      }

      onReleased: if (dragged) root.saveState()

      onWheel: function(event) {
        var up = event.angleDelta.y > 0 || event.angleDelta.x > 0
        if (event.modifiers & Qt.ShiftModifier) {
          root.fps = Math.round(root.clamp(root.fps + (up ? 1 : -1), root.minFps, root.maxFps))
          root.saveState()
        } else {
          root.setScale(root.sizeScale + (up ? 0.05 : -0.05))
        }
      }
    }

    // Right-click menu, drawn inside the window like the original.
    Rectangle {
      id: menu
      visible: false
      z: 10
      width: Math.max(menuColumn.implicitWidth, 120) + Style.spacing.sm * 2
      height: menuColumn.implicitHeight + Style.spacing.sm * 2
      color: Commons.Color.popups.background
      border.color: Commons.Color.popups.border
      border.width: Style.normalBorderWidth

      function openAt(px, py) {
        x = root.clamp(px, 0, window.width - width)
        y = root.clamp(py, 0, window.height - height)
        visible = true
      }

      Column {
        id: menuColumn
        x: Style.spacing.sm
        y: Style.spacing.sm

        Repeater {
          model: [
            { key: "menu.hide", action: function() { menu.visible = false; root.hide() } },
            { key: "menu.reset", action: function() { menu.visible = false; root.reset() } },
            { key: "menu.about", action: function() { menu.visible = false; about.visible = true } }
          ]

          delegate: Rectangle {
            required property var modelData
            width: Math.max(menuColumn.width, label.implicitWidth + Style.spacing.controlPaddingX * 2)
            implicitWidth: label.implicitWidth + Style.spacing.controlPaddingX * 2
            height: label.implicitHeight + Style.spacing.controlPaddingY * 2
            color: rowMouse.containsMouse ? Style.hoverFill : "transparent"

            Text {
              id: label
              anchors.verticalCenter: parent.verticalCenter
              x: Style.spacing.controlPaddingX
              textFormat: Text.PlainText
              text: strings.t(modelData.key)
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.body
            }

            MouseArea {
              id: rowMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: modelData.action()
            }
          }
        }
      }
    }

    Rectangle {
      id: about
      visible: false
      z: 10
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      anchors.margins: window.pad
      height: aboutText.implicitHeight + Style.spacing.lg * 2
      color: Commons.Color.popups.background
      border.color: Commons.Color.popups.border
      border.width: Style.normalBorderWidth

      Text {
        id: aboutText
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: Style.spacing.lg
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        horizontalAlignment: Text.AlignHCenter
        text: strings.t("about.text")
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: about.visible = false
      }
    }
  }
}
