import QtQuick
import Quickshell
import Quickshell.Io
import qs.Ui
import qs.Commons
import "KanataModel.js" as KanataModel

BarWidget {
  id: root
  moduleName: "kanata.layer-indicator"

  property string currentLayer: "base"
  property bool isConnected: false

  readonly property string shortLabel: isConnected ? KanataModel.formatLayerLabel(currentLayer) : "KANATA"
  readonly property string tooltipString: KanataModel.formatTooltip(currentLayer, isConnected) + "\n\nClick to restart Kanata service."

  function restartKanata() {
    if (root.bar && typeof root.bar.run === "function") {
      root.bar.run("systemctl restart kanata.service")
    } else {
      restartProc.running = true
    }
  }

  Process {
    id: restartProc
    command: ["systemctl", "restart", "kanata.service"]
  }

  // Python client that connects to Kanata's TCP server (port 5829),
  // parses the newline-delimited JSON stream for LayerChange events,
  // and reconnects automatically if kanata restarts.
  Process {
    id: tcpClientProc
    command: [
      "python3",
      "-u",
      "-c",
      "import socket, json, time, sys\n" +
      "HOST, PORT = '127.0.0.1', 5829\n" +
      "while True:\n" +
      "    try:\n" +
      "        s = socket.create_connection((HOST, PORT), timeout=5)\n" +
      "        s.settimeout(None)\n" +
      "        sys.stdout.write('CONNECTED\\n')\n" +
      "        sys.stdout.flush()\n" +
      "        buf = ''\n" +
      "        while True:\n" +
      "            data = s.recv(1024)\n" +
      "            if not data:\n" +
      "                break\n" +
      "            buf += data.decode('utf-8', errors='ignore')\n" +
      "            while '\\n' in buf:\n" +
      "                line, buf = buf.split('\\n', 1)\n" +
      "                line = line.strip()\n" +
      "                if not line: continue\n" +
      "                try:\n" +
      "                    msg = json.loads(line)\n" +
      "                    if 'LayerChange' in msg and 'new' in msg['LayerChange']:\n" +
      "                        sys.stdout.write('LAYER:' + msg['LayerChange']['new'] + '\\n')\n" +
      "                        sys.stdout.flush()\n" +
      "                except Exception:\n" +
      "                    pass\n" +
      "    except Exception:\n" +
      "        sys.stdout.write('DISCONNECTED\\n')\n" +
      "        sys.stdout.flush()\n" +
      "    time.sleep(2)\n"
    ]
    running: true
    stdout: SplitParser {
      onRead: function(line) {
        var str = String(line || "").trim()
        if (str === "CONNECTED") {
          root.isConnected = true
        } else if (str === "DISCONNECTED") {
          root.isConnected = false
          root.currentLayer = "base"
        } else if (str.indexOf("LAYER:") === 0) {
          root.isConnected = true
          root.currentLayer = str.substring(6).trim()
        }
      }
    }
    onExited: {
      root.isConnected = false
      restartTimer.restart()
    }
  }

  Timer {
    id: restartTimer
    interval: 2000
    repeat: false
    onTriggered: {
      if (!tcpClientProc.running) {
        tcpClientProc.running = true
      }
    }
  }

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
    active: root.isConnected && root.currentLayer !== "base"
    dimmed: !root.isConnected

    onPressed: function(btn) {
      root.restartKanata()
    }
  }
}
