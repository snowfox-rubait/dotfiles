import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.Commons
import qs.Ui
import "ProfileModel.js" as ProfileModel

Item {
  id: root

  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property string homeDir: Quickshell.env("HOME")
  property var shell: null
  property var manifest: null

  property bool opened: false
  property string targetUrl: ""
  property string targetName: ""
  property int selectedIndex: 0
  property bool rememberSelection: false
  property var profiles: []

  readonly property string configFilePath: homeDir + "/.config/omarchy/webapp-profiles.conf"
  readonly property string chromiumStatePath: homeDir + "/.config/chromium/Local State"

  // Theme-aware tokens matching Omarchy system style
  property color background: Color.menu.background
  property color foreground: Color.menu.text
  property color border: Color.menu.border
  property var borderSpec: Border.surfaceSpec("menu", "border", border, Math.max(1, Style.space(2)))
  property color scrim: Color.menu.scrim
  property color selectedBackground: Color.menu.selectedBackground
  property color accent: Color.accent
  readonly property int cornerRadius: Style.cornerRadius
  property string fontFamily: Style.font.menuFamily
  property int contentMargin: Style.space(18)

  function open(payloadJson) {
    var payload = {}
    try {
      payload = JSON.parse(payloadJson || "{}")
    } catch (e) {}

    root.targetUrl = payload.url || ""
    root.targetName = payload.name || ProfileModel.cleanAppName(payload.name, payload.url)
    root.selectedIndex = 0
    root.rememberSelection = false
    root.opened = true
    loadLocalProfiles()
    Qt.callLater(function() {
      centerCard()
      keyCatcher.forceActiveFocus()
    })
  }

  function centerCard() {
    card.x = Math.round((panel.width - card.width) / 2)
    card.y = Math.round((panel.height - card.height) / 2)
  }

  function close() {
    root.opened = false
  }

  function dismiss() {
    root.opened = false
    if (root.shell && typeof root.shell.hide === "function") {
      root.shell.hide((root.manifest && root.manifest.id) || "webapp.profiles")
    }
  }

  function loadLocalProfiles() {
    if (localStateFile.text()) {
      root.profiles = ProfileModel.parseProfilesFromLocalState(localStateFile.text())
    } else {
      root.profiles = [{
        index: 1,
        dir: "Default",
        name: "Default Profile",
        userName: "",
        initial: "D",
        isDefault: true
      }]
    }
  }

  function launchProfile(profileDir, remember) {
    if (!profileDir) return
    var url = root.targetUrl
    if (remember && url) {
      var currentConf = confFile.text() || ""
      var nextConf = ProfileModel.updateMapping(currentConf, url, profileDir)
      Quickshell.execDetached([
        "bash",
        "-c",
        "mkdir -p ~/.config/omarchy && printf '%s' " + Util.shellQuote(nextConf) + " > ~/.config/omarchy/webapp-profiles.conf"
      ])
    }

    if (url) {
      Quickshell.execDetached([
        "omarchy-launch-webapp",
        url,
        "--profile-directory=" + profileDir
      ])
    }
    root.dismiss()
  }

  FileView {
    id: localStateFile
    path: root.chromiumStatePath
    watchChanges: false
    printErrors: false
    onLoaded: root.loadLocalProfiles()
  }

  FileView {
    id: confFile
    path: root.configFilePath
    watchChanges: true
    printErrors: false
  }

  PanelWindow {
    id: panel
    visible: root.opened
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.namespace: "omarchy-webapp-profiles"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore

    Rectangle {
      anchors.fill: parent
      color: root.scrim

      Behavior on opacity {
        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
      }
    }

    MouseArea {
      anchors.fill: parent
      onClicked: root.dismiss()
    }

    BorderSurface {
      id: card
      width: Math.min(Style.space(520), panel.width - Style.space(32))
      height: card.contentTopInset + card.contentBottomInset + contentContainer.implicitHeight
      radius: root.cornerRadius
      color: root.background
      borderSpec: root.borderSpec
      padding: root.contentMargin

      // Prevent clicks inside card from closing the modal
      MouseArea {
        anchors.fill: parent
        onClicked: {}
      }

      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true

        Keys.priority: Keys.BeforeItem
        Keys.onPressed: function(event) {
          if (event.key === Qt.Key_Escape) {
            root.dismiss()
            event.accepted = true
          } else if (event.key === Qt.Key_Up) {
            if (root.profiles.length > 0) {
              root.selectedIndex = (root.selectedIndex - 1 + root.profiles.length) % root.profiles.length
            }
            event.accepted = true
          } else if (event.key === Qt.Key_Down) {
            if (root.profiles.length > 0) {
              root.selectedIndex = (root.selectedIndex + 1) % root.profiles.length
            }
            event.accepted = true
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (root.profiles.length > 0 && root.selectedIndex < root.profiles.length) {
              var selected = root.profiles[root.selectedIndex]
              root.launchProfile(selected.dir, root.rememberSelection)
            }
            event.accepted = true
          } else if (event.key === Qt.Key_Space) {
            root.rememberSelection = !root.rememberSelection
            event.accepted = true
          } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
            var idx = event.key - Qt.Key_1
            if (idx < root.profiles.length) {
              root.launchProfile(root.profiles[idx].dir, root.rememberSelection)
            }
            event.accepted = true
          }
        }
      }

      Item {
        id: contentContainer
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: card.contentTopInset
        anchors.leftMargin: card.contentLeftInset
        anchors.rightMargin: card.contentRightInset
        implicitHeight: cardColumn.implicitHeight

        Column {
          id: cardColumn
          width: parent.width
          spacing: Style.space(14)

          // Draggable Header
          Item {
            id: headerRow
            width: parent.width
            implicitHeight: headerContent.implicitHeight

            MouseArea {
              id: headerDragArea
              anchors.fill: parent
              cursorShape: Qt.SizeAllCursor
              drag.target: card
              drag.axis: Drag.XAndYAxis
              drag.minimumX: Style.space(16)
              drag.maximumX: panel.width - card.width - Style.space(16)
              drag.minimumY: Style.space(16)
              drag.maximumY: panel.height - card.height - Style.space(16)
            }

            Row {
              id: headerContent
              width: parent.width
              spacing: Style.space(12)

              Rectangle {
                width: Style.space(36)
                height: Style.space(36)
                radius: Math.max(4, Style.cornerRadius - 2)
                color: Qt.darker(root.accent, 2.0)
                anchors.verticalCenter: parent.verticalCenter

                Text {
                  anchors.centerIn: parent
                  text: "\uf268" // Chromium / browser icon
                  color: root.accent
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.title
                }
              }

              Column {
                width: parent.width - Style.space(80)
                spacing: Style.space(2)
                anchors.verticalCenter: parent.verticalCenter

                Text {
                  text: root.targetName ? root.targetName : "Select Browser Profile"
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.title
                  font.bold: true
                  elide: Text.ElideRight
                  width: parent.width
                }

                Text {
                  text: root.targetUrl ? "Opening " + root.targetUrl : "Choose which profile to launch this web app with"
                  color: Qt.darker(root.foreground, 1.4)
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  elide: Text.ElideRight
                  width: parent.width
                }
              }

              // Close [X] button
              Item {
                width: Style.space(28)
                height: Style.space(28)
                anchors.verticalCenter: parent.verticalCenter

                Rectangle {
                  anchors.fill: parent
                  radius: Math.max(2, Style.cornerRadius - 4)
                  color: closeMouse.containsMouse ? Style.hoverFillFor(root.foreground, root.foreground) : "transparent"
                }

                Text {
                  anchors.centerIn: parent
                  text: "\uf00d"
                  color: closeMouse.containsMouse ? Color.urgent : Qt.darker(root.foreground, 1.4)
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                }

                MouseArea {
                  id: closeMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.dismiss()
                }
              }
            }
          }

          // Separator
          Rectangle {
            width: parent.width
            height: 1
            color: Color.menu.border
            opacity: 0.35
          }

          // Profile List
          Column {
            width: parent.width
            spacing: Style.space(8)

            Repeater {
              model: root.profiles

              delegate: Item {
                id: rowRoot
                required property var modelData
                required property int index
                width: cardColumn.width
                implicitHeight: Style.space(52)

                readonly property bool isSelected: root.selectedIndex === rowRoot.index

                Rectangle {
                  anchors.fill: parent
                  radius: Math.max(4, Style.cornerRadius - 2)
                  color: rowRoot.isSelected ? root.selectedBackground : (rowMouse.containsMouse ? Style.hoverFillFor(root.foreground, root.foreground) : "transparent")
                  border.width: rowRoot.isSelected ? 1 : 0
                  border.color: root.accent

                  Behavior on color {
                    ColorAnimation { duration: 120 }
                  }
                }

                // Left: Avatar initial badge
                Rectangle {
                  id: avatarBox
                  width: Style.space(34)
                  height: Style.space(34)
                  radius: width / 2
                  color: rowRoot.isSelected ? root.accent : Qt.darker(root.accent, 1.8)
                  anchors.left: parent.left
                  anchors.leftMargin: Style.space(10)
                  anchors.verticalCenter: parent.verticalCenter

                  Text {
                    anchors.centerIn: parent
                    text: rowRoot.modelData.initial
                    color: rowRoot.isSelected ? root.background : root.foreground
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                    font.bold: true
                  }
                }

                // Center: Profile details
                Column {
                  id: profileInfoCol
                  anchors.left: avatarBox.right
                  anchors.leftMargin: Style.space(12)
                  anchors.right: actionRow.left
                  anchors.rightMargin: Style.space(10)
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: 2

                  Row {
                    spacing: Style.space(6)
                    Text {
                      text: rowRoot.modelData.name
                      color: rowRoot.isSelected ? root.accent : root.foreground
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.body
                      font.bold: true
                    }
                    Text {
                      visible: rowRoot.modelData.isDefault
                      text: "(Default)"
                      color: Qt.darker(root.foreground, 1.5)
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.caption
                      anchors.verticalCenter: parent.verticalCenter
                    }
                  }

                  Text {
                    text: rowRoot.modelData.userName ? rowRoot.modelData.userName : rowRoot.modelData.dir
                    color: Qt.darker(root.foreground, 1.4)
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.caption
                    elide: Text.ElideRight
                    width: parent.width
                  }
                }

                // Right: Action button & quick key badge
                Row {
                  id: actionRow
                  anchors.right: parent.right
                  anchors.rightMargin: Style.space(10)
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.space(8)

                  Button {
                    text: "★ Always Use"
                    foreground: root.foreground
                    fontSize: Style.font.caption
                    horizontalPadding: 8
                    verticalPadding: 4
                    onClicked: root.launchProfile(rowRoot.modelData.dir, true)
                  }

                  Rectangle {
                    width: Style.space(22)
                    height: Style.space(22)
                    radius: 3
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.darker(root.foreground, 1.6)
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                      anchors.centerIn: parent
                      text: String(rowRoot.index + 1)
                      color: Qt.darker(root.foreground, 1.3)
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.caption
                      font.bold: true
                    }
                  }
                }

                MouseArea {
                  id: rowMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onEntered: root.selectedIndex = rowRoot.index
                  onClicked: root.launchProfile(rowRoot.modelData.dir, root.rememberSelection)
                }
              }
            }
          }

          // Separator
          Rectangle {
            width: parent.width
            height: 1
            color: Color.menu.border
            opacity: 0.35
          }

          // Footer
          Item {
            width: parent.width
            implicitHeight: Style.space(28)

            Row {
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(8)

              Item {
                width: Style.space(18)
                height: Style.space(18)
                anchors.verticalCenter: parent.verticalCenter

                Rectangle {
                  anchors.fill: parent
                  radius: 3
                  color: root.rememberSelection ? root.accent : "transparent"
                  border.width: 1
                  border.color: root.accent

                  Text {
                    visible: root.rememberSelection
                    anchors.centerIn: parent
                    text: "\uf00c"
                    color: root.background
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.caption
                  }
                }

                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.rememberSelection = !root.rememberSelection
                }
              }

              Text {
                text: "Remember selection for this app"
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
                anchors.verticalCenter: parent.verticalCenter

                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.rememberSelection = !root.rememberSelection
                }
              }
            }

            Text {
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              text: "[1-9] Quick Pick  •  [Enter] Open  •  [Esc] Cancel"
              color: Qt.darker(root.foreground, 1.6)
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
            }
          }
        }
      }
    }
  }
}
