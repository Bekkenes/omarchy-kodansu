import QtQuick
import Quickshell
import qs.Ui
import qs.Commons
import qs.Commons as Commons

// Bar button for KoDansu. Left-click shows or hides the dancer; right-click
// opens a panel with the animation picker, size and speed sliders, "move here"
// and reset. The widget talks to the plugin's own service instance; if that is
// not loaded it falls back to the service's IPC target for show/hide.
BarWidget {
  id: root
  moduleName: "io.github.bekkenes.kodansu"

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  readonly property var service: bar && bar.shell ? bar.shell.serviceFor("io.github.bekkenes.kodansu") : null
  readonly property bool shown: service ? service.shown === true : false
  property bool popupOpen: false

  function close() { popupOpen = false }

  function toggleShown() {
    if (service) service.toggle()
    else if (bar) bar.run("omarchy-shell kodansu toggle")
  }

  // A mini dancer: dances in step with the big one while she is shown, and
  // stands still, dimmed, while she is hidden. The frames carry empty space
  // around her, so the whole frame is drawn a little taller than the bar text.
  readonly property real frameAspect: service && service.baseHeight > 0 ? service.baseWidth / service.baseHeight : 307 / 219
  readonly property int miniHeight: Math.max(16, Math.round(barSize * 0.9))
  readonly property int miniWidth: Math.round(miniHeight * frameAspect)

  implicitWidth: (vertical ? Math.min(miniWidth, barSize) : miniWidth) + Style.space(4)
  implicitHeight: barSize

  Dancer {
    id: mini
    anchors.centerIn: parent
    width: root.vertical ? Math.min(root.miniWidth, root.barSize) : root.miniWidth
    height: Math.round(width / root.frameAspect)
    readonly property int shownFrame: root.service && root.shown ? root.service.frame : 0
    frameSource: root.service
      ? root.service.frameUrl(shownFrame)
      : Qt.resolvedUrl("animations/konata/000.png")
    animated: root.service ? root.service.animated : false
    animatedSource: root.service ? root.service.animatedUrl : ""
    frame: shownFrame
    sourceSize: Qt.size(width * 2, height * 2)
    opacity: root.shown ? 1.0 : 0.45
    Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
  }

  MouseArea {
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor
    onClicked: function(event) {
      if (event.button === Qt.RightButton) root.popupOpen = !root.popupOpen
      else root.toggleShown()
    }
    onEntered: if (root.bar) root.bar.showTooltip(root, root.shown ? strings.t("bar.tooltipShown") : strings.t("bar.tooltipHidden"))
    onExited: if (root.bar) root.bar.hideTooltip(root)
  }

  KeyboardPanel {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(260))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      anchors.fill: parent
      spacing: Style.space(8)

      Item {
        width: parent.width
        height: Math.max(title.implicitHeight, toggle.implicitHeight)

        Text {
          id: title
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: strings.t("panel.title")
          color: root.bar ? root.bar.foreground : Commons.Color.foreground
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }

        ToggleSwitch {
          id: toggle
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          checked: root.shown
          foreground: root.bar ? root.bar.foreground : Commons.Color.foreground
          onToggled: root.toggleShown()
        }
      }

      Text {
        visible: !root.service
        width: parent.width
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        text: strings.t("panel.serviceMissing")
        color: Qt.darker(root.bar ? root.bar.foreground : Commons.Color.foreground, 1.3)
        font.family: root.bar ? root.bar.fontFamily : Style.font.family
        font.pixelSize: Style.font.caption
      }

      Column {
        visible: !!root.service
        width: parent.width
        spacing: Style.space(8)

        PanelSeparator { foreground: root.bar ? root.bar.foreground : Commons.Color.foreground }

        // One row per animation; only shown once there is more than one.
        PanelSectionHeader {
          visible: root.service ? root.service.animations.length > 1 : false
          foreground: root.bar ? root.bar.foreground : Commons.Color.foreground
          text: strings.t("panel.animation")
        }

        Column {
          visible: root.service ? root.service.animations.length > 1 : false
          width: parent.width

          Repeater {
            model: root.service ? root.service.animations : []

            Button {
              required property var modelData
              width: parent.width
              leftAlign: true
              text: modelData.label
              selected: root.service ? root.service.currentName === modelData.name : false
              foreground: root.bar ? root.bar.foreground : Commons.Color.foreground
              onClicked: if (root.service) root.service.setAnimation(modelData.name)
            }
          }
        }

        PanelSectionHeader {
          foreground: root.bar ? root.bar.foreground : Commons.Color.foreground
          text: strings.t("panel.size").arg(Math.round((root.service ? root.service.sizeScale : 1) * 100))
        }

        PanelSlider {
          bar: root.bar
          width: parent.width
          minimum: root.service ? root.service.minScale : 0.5
          maximum: root.service ? root.service.maxScale : 2.0
          step: 0.05
          value: root.service ? root.service.sizeScale : 1
          onMoved: function(v) { if (root.service) root.service.setScale(v) }
        }

        PanelSectionHeader {
          foreground: root.bar ? root.bar.foreground : Commons.Color.foreground
          text: strings.t("panel.speed").arg(root.service ? root.service.fps : 12)
        }

        PanelSlider {
          bar: root.bar
          width: parent.width
          minimum: root.service ? root.service.minFps : 4
          maximum: root.service ? root.service.maxFps : 30
          step: 1
          integer: true
          value: root.service ? root.service.fps : 12
          onMoved: function(v) { if (root.service) root.service.setFps(v) }
        }

        PanelSeparator { foreground: root.bar ? root.bar.foreground : Commons.Color.foreground }

        Row {
          spacing: Style.space(8)

          Button {
            text: strings.t("panel.here")
            foreground: root.bar ? root.bar.foreground : Commons.Color.foreground
            onClicked: if (root.service) root.service.here()
          }

          Button {
            text: strings.t("panel.reset")
            foreground: root.bar ? root.bar.foreground : Commons.Color.foreground
            onClicked: if (root.service) root.service.reset()
          }
        }

        Button {
          text: strings.t("panel.addOwn")
          tooltipText: strings.t("panel.addOwnTip")
          foreground: root.bar ? root.bar.foreground : Commons.Color.foreground
          onClicked: if (root.service) root.service.openAnimationsFolder()
        }

        Text {
          width: parent.width
          wrapMode: Text.Wrap
          textFormat: Text.PlainText
          text: strings.t("panel.hint")
          color: Qt.darker(root.bar ? root.bar.foreground : Commons.Color.foreground, 1.4)
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.caption
        }
      }
    }
  }
}
