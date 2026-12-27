import QtQuick
import Quickshell
import Quickshell.Io
import qs.Ui
import qs.Commons
import "Fcitx5Model.js" as Fcitx5Model

BarWidget {
  id: root
  moduleName: "fcitx5.input-method"

  property string currentUniqueName: ""
  property string currentFullName: ""
  property string currentLabel: ""
  property string currentLanguage: ""
  property var enabledIMs: []

  property bool fcitx5Available: false
  property bool refreshPending: false

  readonly property string shortLabel: Fcitx5Model.formatShortLabel(
    currentUniqueName,
    currentFullName,
    currentLabel,
    currentLanguage
  )

  readonly property string nextIMName: Fcitx5Model.findNextIM(currentUniqueName, enabledIMs)
  readonly property string prevIMName: Fcitx5Model.findPrevIM(currentUniqueName, enabledIMs)

  readonly property string tooltipString: Fcitx5Model.formatTooltip(
    currentUniqueName,
    currentFullName,
    currentLabel,
    currentLanguage,
    nextIMName,
    enabledIMs
  )

  function refresh() {
    if (queryProc.running) {
      refreshPending = true
      return
    }
    refreshPending = false
    queryProc.running = true

    if (enabledIMs.length === 0 && !groupProc.running) {
      groupProc.running = true
    }
  }

  function refreshGroup() {
    if (!groupProc.running) {
      groupProc.running = true
    }
  }

  function cycleNext() {
    var next = Fcitx5Model.findNextIM(currentUniqueName, enabledIMs)
    if (!next || !root.bar) return
    root.bar.run("busctl --user call org.fcitx.Fcitx5 /controller org.fcitx.Fcitx.Controller1 SetCurrentIM s " + Util.shellQuote(next))
    debounceTimer.restart()
  }

  function cyclePrev() {
    var prev = Fcitx5Model.findPrevIM(currentUniqueName, enabledIMs)
    if (!prev || !root.bar) return
    root.bar.run("busctl --user call org.fcitx.Fcitx5 /controller org.fcitx.Fcitx.Controller1 SetCurrentIM s " + Util.shellQuote(prev))
    debounceTimer.restart()
  }

  function openConfig() {
    if (!root.bar) return
    root.bar.run("fcitx5-configtool")
  }

  Component.onCompleted: {
    refresh()
    refreshGroup()
  }

  // D-Bus signal subscription
  // Monitors NewIcon, NewToolTip, InputMethodGroupsChanged, and LayoutUpdated
  Process {
    id: monitorProc
    command: [
      "busctl",
      "--user",
      "--match=type='signal',interface='org.kde.StatusNotifierItem'",
      "--match=type='signal',interface='org.fcitx.Fcitx.Controller1'",
      "--match=type='signal',interface='com.canonical.dbusmenu'",
      "monitor"
    ]
    running: true
    stdout: SplitParser {
      onRead: function(line) {
        if (line && line.indexOf("InputMethodGroupsChanged") !== -1) {
          root.refreshGroup()
        }
        debounceTimer.restart()
      }
    }
    onExited: {
      restartMonitorTimer.restart()
    }
  }

  // Current IM query
  Process {
    id: queryProc
    command: [
      "busctl",
      "--user",
      "call",
      "--json=short",
      "org.fcitx.Fcitx5",
      "/controller",
      "org.fcitx.Fcitx.Controller1",
      "CurrentInputMethodInfo"
    ]
    onRunningChanged: {
      if (running) {
        stallTimer.restart()
        return
      }
      stallTimer.stop()
      if (root.refreshPending) {
        root.refresh()
      }
    }
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var parsed = Fcitx5Model.parseCurrentIM(text)
        if (parsed && parsed.uniqueName) {
          root.fcitx5Available = true
          root.currentUniqueName = parsed.uniqueName
          root.currentFullName = parsed.name
          root.currentLabel = parsed.label
          root.currentLanguage = parsed.languageCode
        }
      }
    }
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        root.fcitx5Available = false
      }
    }
  }

  // Full group IMs query
  Process {
    id: groupProc
    command: [
      "busctl",
      "--user",
      "call",
      "--json=short",
      "org.fcitx.Fcitx5",
      "/controller",
      "org.fcitx.Fcitx.Controller1",
      "FullInputMethodGroupInfo",
      "s",
      ""
    ]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var list = Fcitx5Model.parseGroupIMs(text)
        if (Array.isArray(list) && list.length > 0) {
          root.enabledIMs = list
        }
      }
    }
  }

  Timer {
    id: debounceTimer
    interval: 50
    repeat: false
    onTriggered: root.refresh()
  }

  Timer {
    id: restartMonitorTimer
    interval: 2500
    repeat: false
    onTriggered: {
      if (!monitorProc.running) {
        monitorProc.running = true
      }
    }
  }

  Timer {
    id: stallTimer
    interval: 5000
    repeat: false
    onTriggered: {
      queryProc.running = false
      debounceTimer.restart()
    }
  }

  // Periodic sanity check poll
  Timer {
    interval: 15000
    repeat: true
    running: true
    onTriggered: {
      root.refresh()
      root.refreshGroup()
    }
  }

  visible: root.shortLabel !== ""
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.shortLabel
    fontSize: Style.font.caption
    horizontalMargin: 6
    tooltipText: root.tooltipString
    onPressed: function(btn) {
      if (btn === Qt.LeftButton) {
        root.cycleNext()
      } else if (btn === Qt.RightButton) {
        root.openConfig()
      }
    }
    onWheelMoved: function(delta) {
      if (delta > 0) {
        root.cyclePrev()
      } else {
        root.cycleNext()
      }
    }
  }
}
