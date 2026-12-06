pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "io.github.tl-kls.standby"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool popupOpen: false
  function close() { popupOpen = false }

  readonly property string pluginDir: decodeURIComponent(Qt.resolvedUrl(".").toString().replace(/^file:\/\//, "")).replace(/\/$/, "")
  readonly property string launcherPath: pluginDir + "/standby/launch.sh"

  function launchScene(sceneIndex) {
    root.popupOpen = false
    if (launchProc.running) return
    var args = ["bash", root.launcherPath, "force"]
    if (sceneIndex >= 0 && sceneIndex <= 4) {
      args.push("--scene", String(sceneIndex))
    }
    launchProc.command = args
    launchProc.running = true
  }

  Process {
    id: launchProc
    running: false
  }

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  Commons.ShellIpc {
    target: "io.github.tl-kls.standby"
    function launch(): void { root.launchScene(-1) }
    function scene(index: int): void { root.launchScene(index) }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󱄄"
    tooltipText: strings.t("tooltip")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        root.popupOpen = !root.popupOpen
      } else {
        root.launchScene(-1)
      }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(220))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(6)

      Text {
        textFormat: Text.PlainText
        text: strings.t("title")
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.subtitle
        font.bold: true
      }

      Text {
        textFormat: Text.PlainText
        text: strings.t("subtitle")
        color: Commons.Color.muted
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }

      Repeater {
        model: [
          { idx: 0, key: "scene0" },
          { idx: 1, key: "scene1" },
          { idx: 2, key: "scene2" },
          { idx: 3, key: "scene3" },
          { idx: 4, key: "scene4" }
        ]

        Rectangle {
          id: rowItem
          required property var modelData
          width: column.width
          height: Style.space(28)
          radius: Style.space(4)
          color: rowHover.containsMouse ? Style.hoverFill : "transparent"

          Text {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: Style.space(8)
            anchors.right: parent.right
            anchors.rightMargin: Style.space(8)
            textFormat: Text.PlainText
            text: strings.t(rowItem.modelData.key)
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            elide: Text.ElideRight
          }

          MouseArea {
            id: rowHover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.launchScene(rowItem.modelData.idx)
          }
        }
      }
    }
  }
}
