import QtQuick
import QtQuick.Effects
import Qt.labs.folderlistmodel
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
// right-click for the menu. Where she stands, how big she is, which animation
// plays and whether she is shown are saved to $XDG_STATE_HOME/kodansu.json.
//
// Animations are folders: the built-in ones under animations/ in the plugin,
// and the user's own under $XDG_CONFIG_HOME/kodansu/animations/. A folder holds
// either numbered PNG frames or one GIF/WebP. A user folder with the same name
// as a built-in one replaces it.
//
// IPC (omarchy-shell kodansu <fn>): toggle, show, hide, here, reset, next,
// animation <name>, animations, rescan.
Item {
  id: root

  property var shell: null
  property var manifest: null

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // Every size is relative to the current animation's frame size. Konata's
  // frames are 307x219, which stands in until a frame has been read.
  readonly property int baseWidth: probe.implicitWidth > 0 ? probe.implicitWidth : 307
  readonly property int baseHeight: probe.implicitHeight > 0 ? probe.implicitHeight : 219
  readonly property string defaultAnimation: "konata"
  readonly property real minScale: 0.5
  readonly property real maxScale: 2.0
  readonly property int minFps: 4
  readonly property int maxFps: 30
  readonly property int defaultFps: 12
  readonly property int edgeGap: 40

  readonly property string home: Quickshell.env("HOME") || ""
  readonly property string statePath: (Quickshell.env("XDG_STATE_HOME") || home + "/.local/state") + "/kodansu.json"
  readonly property string userAnimationsPath: (Quickshell.env("XDG_CONFIG_HOME") || home + "/.config") + "/kodansu/animations"

  // Saved state. x and y are the window's top-left corner on its screen, in
  // logical pixels; -1 means "the default bottom-right corner".
  property bool loaded: false
  property bool shown: true
  property string screenName: ""
  property real posX: -1
  property real posY: -1
  property real sizeScale: 1.0
  property int fps: defaultFps
  property string animationName: defaultAnimation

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
    // Older state files have no animation: they keep dancing as Konata.
    root.animationName = typeof data.animation === "string" && data.animation !== "" ? data.animation.slice(0, 64) : defaultAnimation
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
      fps: root.fps,
      animation: root.animationName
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

  // ------------------------------------------------------------ animations

  // Every animation folder found, as { name, label, folder }, sorted by label.
  property var animations: []

  FolderListModel {
    id: builtinFolders
    folder: Qt.resolvedUrl("animations")
    showFiles: false
    showDirs: true
    showDotAndDotDot: false
    onCountChanged: root.readAnimations()
    onStatusChanged: if (status === FolderListModel.Ready) root.readAnimations()
  }

  // Watched, so a folder dropped in shows up in the picker right away. If the
  // animations folder itself did not exist when the shell started, rescan()
  // starts watching it.
  FolderListModel {
    id: userFolders
    folder: Util.fileUrl(root.userAnimationsPath)
    showFiles: false
    showDirs: true
    showDotAndDotDot: false
    onCountChanged: root.readAnimations()
    onStatusChanged: if (status === FolderListModel.Ready) root.readAnimations()
  }

  function labelFor(name) {
    var words = String(name).replace(/[-_]+/g, " ").trim()
    return words.charAt(0).toUpperCase() + words.slice(1)
  }

  function readAnimations() {
    var byName = {}
    var models = [builtinFolders, userFolders]
    for (var m = 0; m < models.length; m++) {
      for (var i = 0; i < models[m].count; i++) {
        var name = String(models[m].get(i, "fileName"))
        if (name === "" || name.charAt(0) === ".") continue
        byName[name] = { name: name, label: labelFor(name), folder: String(models[m].get(i, "fileUrl")) }
      }
    }
    var list = []
    for (var key in byName) list.push(byName[key])
    list.sort(function(a, b) { return a.label.localeCompare(b.label) })
    root.animations = list
  }

  function findAnimation(name) {
    for (var i = 0; i < root.animations.length; i++) {
      if (root.animations[i].name === name) return root.animations[i]
    }
    return null
  }

  // The animation on screen: the chosen one, or Konata while it is missing
  // or has no frames, without forgetting the choice.
  property bool chosenIsEmpty: false
  readonly property var currentAnimation: {
    var chosen = root.chosenIsEmpty ? null : findAnimation(root.animationName)
    return chosen || findAnimation(defaultAnimation) || (root.animations.length > 0 ? root.animations[0] : null)
  }
  readonly property string currentName: currentAnimation ? currentAnimation.name : ""
  readonly property string currentLabel: currentAnimation ? currentAnimation.label : ""

  // The current animation's frames: either one GIF/WebP (animated) or the
  // PNGs in natural order, so 2.png comes before 10.png.
  property bool animated: false
  property string animatedUrl: ""
  property var frameUrls: []

  FolderListModel {
    id: frameFolder
    folder: root.currentAnimation ? root.currentAnimation.folder : ""
    showDirs: false
    caseSensitive: false
    nameFilters: ["*.png", "*.gif", "*.webp"]
    onCountChanged: root.readFrames()
    onStatusChanged: if (status === FolderListModel.Ready) root.readFrames()
  }

  // Compares runs of digits as numbers. QML's localeCompare ignores the
  // numeric option, so this is done by hand.
  function naturalCompare(a, b) {
    var pa = String(a).toLowerCase().match(/\d+|\D+/g) || []
    var pb = String(b).toLowerCase().match(/\d+|\D+/g) || []
    for (var i = 0; i < Math.min(pa.length, pb.length); i++) {
      var na = /^\d/.test(pa[i]), nb = /^\d/.test(pb[i])
      if (na && nb) {
        var diff = parseInt(pa[i], 10) - parseInt(pb[i], 10)
        if (diff !== 0) return diff
      } else if (pa[i] !== pb[i]) {
        return pa[i] < pb[i] ? -1 : 1
      }
    }
    return pa.length - pb.length
  }

  function readFrames() {
    if (frameFolder.status !== FolderListModel.Ready) return
    var pngs = [], moving = []
    for (var i = 0; i < frameFolder.count; i++) {
      var name = String(frameFolder.get(i, "fileName"))
      var entry = { name: name, url: String(frameFolder.get(i, "fileUrl")) }
      if (/\.png$/i.test(name)) pngs.push(entry)
      else moving.push(entry)
    }
    pngs.sort(function(a, b) { return naturalCompare(a.name, b.name) })
    moving.sort(function(a, b) { return naturalCompare(a.name, b.name) })

    root.animated = pngs.length === 0 && moving.length > 0
    root.animatedUrl = root.animated ? moving[0].url : ""
    root.frameUrls = pngs.map(function(p) { return p.url })
    root.frame = 0

    // A chosen folder with nothing in it falls back to Konata until the user
    // picks again. The model reads as empty for a moment while it switches
    // folders, so look again shortly before deciding.
    if (pngs.length === 0 && moving.length === 0) emptyCheck.restart()
    else emptyCheck.stop()
  }

  Timer {
    id: emptyCheck
    interval: 300
    onTriggered: {
      if (frameFolder.status === FolderListModel.Ready && frameFolder.count === 0
          && root.currentName === root.animationName && root.currentName !== defaultAnimation)
        root.chosenIsEmpty = true
    }
  }

  // Reads the size, and for a GIF/WebP the frame count, of the current
  // animation. Not drawn.
  AnimatedImage {
    id: probe
    visible: false
    playing: false
    cache: false
    source: root.animated ? root.animatedUrl : (root.frameUrls.length > 0 ? root.frameUrls[0] : "")
  }

  readonly property int frameCount: root.animated ? probe.frameCount : root.frameUrls.length

  // The current animation frame, shared with the bar widget's mini dancer.
  property int frame: 0

  function frameUrl(index) {
    if (root.frameUrls.length === 0) return ""
    return root.frameUrls[((index % root.frameUrls.length) + root.frameUrls.length) % root.frameUrls.length]
  }

  function setAnimation(name) {
    if (!findAnimation(name)) return false
    root.chosenIsEmpty = false
    root.animationName = name
    root.frame = 0
    saveState()
    return true
  }

  function nextAnimation() {
    if (root.animations.length < 2) return
    var index = 0
    for (var i = 0; i < root.animations.length; i++) {
      if (root.animations[i].name === root.currentName) index = i
    }
    setAnimation(root.animations[(index + 1) % root.animations.length].name)
  }

  // Watch the user's folder again, e.g. after it was first created, and
  // re-read the current animation's frames.
  function rescan() {
    userFolders.folder = ""
    userFolders.folder = Util.fileUrl(root.userAnimationsPath)
    frameFolder.folder = ""
    frameFolder.folder = Qt.binding(function() { return root.currentAnimation ? root.currentAnimation.folder : "" })
    root.chosenIsEmpty = false
  }

  // Create the user's animations folder if needed and open it in the file
  // manager.
  function openAnimationsFolder() {
    Quickshell.execDetached(["bash", "-c", "mkdir -p \"$1\" && xdg-open \"$1\"", "kodansu", root.userAnimationsPath])
    rescanTimer.restart()
  }

  Timer {
    id: rescanTimer
    interval: 500
    onTriggered: root.rescan()
  }

  Timer {
    interval: Math.round(1000 / root.fps)
    repeat: true
    running: window.visible && root.frameCount > 0
    onTriggered: root.frame = (root.frame + 1) % root.frameCount
  }

  ShellIpc {
    target: "kodansu"

    function toggle(): void { root.toggle() }
    function show(): void { root.show() }
    function hide(): void { root.hide() }
    function here(): void { root.here() }
    function reset(): void { root.reset() }
    function next(): void { root.nextAnimation() }
    function animation(name: string): string { return root.setAnimation(name) ? "ok" : "unknown" }
    function animations(): string { return root.animations.map(function(a) { return a.name }).join("\n") }
    function rescan(): void { root.rescan() }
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

    Dancer {
      id: sprite
      x: window.pad
      y: window.pad
      width: window.spriteWidth
      height: window.spriteHeight
      frameSource: root.frameUrl(root.frame)
      animated: root.animated
      animatedSource: root.animatedUrl
      frame: root.frame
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
          model: {
            var rows = [
              { key: "menu.hide", action: function() { menu.visible = false; root.hide() } }
            ]
            if (root.animations.length > 1)
              rows.push({ key: "menu.next", action: function() { root.nextAnimation() } })
            rows.push({ key: "menu.reset", action: function() { menu.visible = false; root.reset() } })
            rows.push({ key: "menu.about", action: function() { menu.visible = false; about.visible = true } })
            return rows
          }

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
              text: modelData.key === "menu.next" ? strings.t(modelData.key).arg(root.currentLabel) : strings.t(modelData.key)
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
