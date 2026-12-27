import QtQuick
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "rubait.kanata-restart"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "\u{F030C}"
    tooltipText: strings.t("tooltip")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.LeftButton) {
        root.bar.run("systemctl restart kanata.service")
      }
    }
  }
}
