import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Панель плагина: состояние юнита, порт/secret, Start/Stop/Restart и
// «Открыть в Telegram». Поведение popup (Escape, клик вне окна, якорь)
// целиком на KeyboardPanel; статус и действия берутся у BarWidget.qml.
Panel {
  id: root
  moduleName: "doopath.tg-ws-proxy"
  ipcTarget: "doopath.tg-ws-proxy"
  manageIpc: false

  property var anchorItem: null

  // Ссылка на BarWidget.qml: владелец статуса, опроса и процессов действий.
  property var hostWidget: null
  readonly property var barIdentity: hostWidget || root
  readonly property var host: hostWidget

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  readonly property bool installed: host ? host.installed === true : false
  readonly property string serviceState: host ? String(host.serviceState) : "unknown"
  readonly property string activeState: host ? String(host.activeState) : ""
  readonly property string subState: host ? String(host.subState) : ""
  readonly property string uptimeText: host ? String(host.uptimeText) : ""
  readonly property string listenPort: host ? String(host.listenPort) : ""
  readonly property string secret: host ? String(host.secret) : ""
  readonly property string unitFileState: host ? String(host.unitFileState) : ""
  readonly property string telegramLink: host ? String(host.telegramLink) : ""
  readonly property bool busy: host ? host.busy === true : false
  readonly property string busyVerb: host ? String(host.busyVerb) : ""
  readonly property string lastError: host ? String(host.lastError) : ""

  readonly property bool serviceActive: serviceState === "active"
  readonly property bool missing: serviceState === "missing"
  readonly property bool failed: serviceState === "failed"
  readonly property bool autostartOn: unitFileState === "enabled" || unitFileState === "enabled-runtime"

  readonly property color contentForeground: bar ? bar.foreground : Commons.Color.foreground
  readonly property string contentFontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property color dim: Qt.darker(contentForeground, 1.45)
  readonly property color accent: Commons.Color.accent
  readonly property color danger: Commons.Color.urgent

  readonly property color statusColor: serviceActive ? accent
    : failed ? danger
    : (missing || serviceState === "unknown") ? dim
    : contentForeground

  readonly property string statusText: {
    if (host && host.probed !== true) return strings.t("status.checking")
    if (missing) return strings.t("status.missing")
    if (busy) return strings.t("status.working").arg(busyVerb)
    if (failed) return strings.t("status.failed")
    if (serviceActive) return strings.t("status.active")
    var label = activeState !== "" ? activeState : "unknown"
    if (subState !== "" && subState !== activeState) label += " / " + subState
    return label
  }

  function open() {
    if (host && typeof host.refresh === "function") host.refresh()
    root.controller.show()
  }

  function close() {
    root.controller.hide()
  }

  function toggle() {
    if (root.opened) root.close()
    else root.open()
  }

  function act(verb) {
    if (host && typeof host.runAction === "function") host.runAction(verb)
  }

  component InfoRow: Item {
    id: infoRow
    property string label: ""
    property string value: ""
    property color valueColor: root.contentForeground
    width: parent ? parent.width : 0
    implicitHeight: Math.max(infoLabel.implicitHeight, infoValue.implicitHeight)
    Text {
      id: infoLabel
      textFormat: Text.PlainText
      text: infoRow.label
      color: root.dim
      font.family: root.contentFontFamily
      font.pixelSize: Style.font.bodySmall
    }
    Text {
      id: infoValue
      textFormat: Text.PlainText
      text: infoRow.value
      color: infoRow.valueColor
      font.family: root.contentFontFamily
      font.pixelSize: Style.font.bodySmall
      horizontalAlignment: Text.AlignRight
      elide: Text.ElideRight
      anchors.right: parent.right
      width: Math.max(0, parent.width - infoLabel.implicitWidth - Style.space(12))
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: root.anchorItem
    owner: root.barIdentity
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(340))
    contentHeight: panel.fittedContentHeight(column.implicitHeight)

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onCloseRequested: root.close()

      Column {
        id: column
        width: parent.width
        spacing: Style.space(10)

        // ---- Шапка: самолётик + название + состояние --------------------
        Row {
          id: hero
          width: parent.width
          spacing: Style.space(12)

          Text {
            id: glyph
            text: "\uf2c6"
            color: root.statusColor
            font.family: root.contentFontFamily
            font.pixelSize: Style.font.display
            anchors.verticalCenter: parent.verticalCenter
          }

          Column {
            width: Math.max(0, hero.width - glyph.implicitWidth - hero.spacing)
            spacing: Style.space(2)
            anchors.verticalCenter: parent.verticalCenter

            Text {
              textFormat: Text.PlainText
              text: strings.t("tooltip.title")
              color: root.contentForeground
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.heading
              font.bold: true
            }

            Text {
              textFormat: Text.PlainText
              text: root.statusText
              color: root.statusColor
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.bodySmall
              width: parent.width
              elide: Text.ElideRight
            }
          }
        }

        PanelSeparator {
          visible: !root.missing
          foreground: root.contentForeground
        }

        // ---- Состояние, uptime, порт, secret, автозапуск ----------------
        Column {
          width: parent.width
          spacing: Style.space(4)
          visible: !root.missing

          InfoRow {
            label: strings.t("panel.state")
            value: root.statusText
            valueColor: root.statusColor
          }

          InfoRow {
            visible: root.serviceActive && root.uptimeText !== ""
            label: strings.t("panel.uptime")
            value: root.uptimeText
          }

          InfoRow {
            visible: root.listenPort !== ""
            label: strings.t("panel.port")
            value: root.listenPort
          }

          InfoRow {
            visible: root.secret !== ""
            label: strings.t("panel.secret")
            value: root.secret
          }

          InfoRow {
            visible: root.unitFileState !== ""
            label: strings.t("panel.autostart")
            value: root.autostartOn ? strings.t("panel.enabled") : strings.t("panel.disabled")
            valueColor: root.autostartOn ? root.accent : root.dim
          }
        }

        // ---- Секрета нет в юните — ссылку не собрать --------------------
        Text {
          visible: !root.missing && root.secret === ""
          textFormat: Text.PlainText
          text: strings.t("panel.no_secret")
          color: root.danger
          font.family: root.contentFontFamily
          font.pixelSize: Style.font.bodySmall
          width: parent.width
          wrapMode: Text.Wrap
        }

        // ---- Ошибка последнего действия ---------------------------------
        Text {
          visible: root.lastError !== ""
          textFormat: Text.PlainText
          text: root.lastError
          color: root.danger
          font.family: root.contentFontFamily
          font.pixelSize: Style.font.bodySmall
          width: parent.width
          wrapMode: Text.Wrap
          maximumLineCount: 4
          elide: Text.ElideRight
        }

        // ---- Не установлен ----------------------------------------------
        Column {
          width: parent.width
          spacing: Style.space(6)
          visible: root.missing

          Text {
            textFormat: Text.PlainText
            text: strings.t("panel.missing_title")
            color: root.contentForeground
            font.family: root.contentFontFamily
            font.pixelSize: Style.font.body
          }

          Text {
            textFormat: Text.PlainText
            text: strings.t("panel.missing_hint")
            color: root.dim
            font.family: root.contentFontFamily
            font.pixelSize: Style.font.bodySmall
            width: parent.width
            wrapMode: Text.Wrap
          }
        }

        // ---- Индикатор выполняющейся команды ----------------------------
        Text {
          visible: root.busy
          textFormat: Text.PlainText
          text: strings.t("panel.working")
          color: root.dim
          font.family: root.contentFontFamily
          font.pixelSize: Style.font.bodySmall
        }

        // ---- Start / Stop / Restart ------------------------------------
        Row {
          width: parent.width
          spacing: Style.space(8)
          visible: !root.missing

          Button {
            visible: !root.serviceActive
            width: parent.width
            height: implicitHeight
            text: strings.t("panel.start")
            foreground: root.contentForeground
            fontFamily: root.contentFontFamily
            fontSize: Style.font.body
            bordered: true
            enabled: root.installed && !root.busy
            opacity: enabled ? 1 : 0.45
            onClicked: root.act("start")
          }

          Button {
            visible: root.serviceActive
            width: (parent.width - parent.spacing) / 2
            text: strings.t("panel.stop")
            foreground: root.contentForeground
            fontFamily: root.contentFontFamily
            fontSize: Style.font.body
            bordered: true
            enabled: root.installed && !root.busy
            opacity: enabled ? 1 : 0.45
            onClicked: root.act("stop")
          }

          Button {
            visible: root.serviceActive
            width: (parent.width - parent.spacing) / 2
            text: strings.t("panel.restart")
            foreground: root.contentForeground
            fontFamily: root.contentFontFamily
            fontSize: Style.font.body
            bordered: true
            enabled: root.installed && !root.busy
            opacity: enabled ? 1 : 0.45
            onClicked: root.act("restart")
          }
        }

        // ---- Open in Telegram / Logs ------------------------------------
        Row {
          width: parent.width
          spacing: Style.space(8)
          visible: !root.missing

          Button {
            width: root.secret !== "" ? (parent.width - parent.spacing) * 0.62 : parent.width
            text: strings.t("panel.open_telegram")
            foreground: root.contentForeground
            fontFamily: root.contentFontFamily
            fontSize: Style.font.body
            bordered: true
            enabled: root.telegramLink !== "" && !root.busy
            opacity: enabled ? 1 : 0.45
            onClicked: if (root.host) root.host.openInTelegram()
          }

          Button {
            visible: root.secret !== ""
            width: (parent.width - parent.spacing) * 0.38
            text: strings.t("panel.logs")
            foreground: root.contentForeground
            fontFamily: root.contentFontFamily
            fontSize: Style.font.body
            bordered: true
            enabled: !root.busy
            opacity: enabled ? 1 : 0.45
            onClicked: if (root.host) root.host.openLogs()
          }
        }
      }
    }
  }
}
