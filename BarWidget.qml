import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Состояние user-юнита tg-ws-proxy в баре и точка входа для панели.
//
// Всё живёт в пользовательской сессии: юнит — `systemctl --user`, root-helper
// не нужен. Статус опрашивается не чаще раза в 2.5 с; действия идут фиксированным
// набором argv без shell, поэтому подставлять строки в командную строку негде.
BarWidget {
  id: root
  moduleName: "doopath.tg-ws-proxy"

  readonly property string serviceName: "tg-ws-proxy"

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // ---- Состояние, обновляемое опросом -------------------------------------
  property bool probed: false
  property string activeState: ""
  property string subState: ""
  property string loadState: ""
  property string unitFileState: ""
  property int uptimeSeconds: -1

  // ---- Параметры из ExecStart (для ссылки tg://) ---------------------------
  property string listenPort: ""
  property string secret: ""
  property string listenHost: "127.0.0.1"

  // ---- Действие в полёте ---------------------------------------------------
  property bool busy: false
  property string busyVerb: ""
  property string lastError: ""

  readonly property bool installed: probed && loadState !== "" && loadState !== "not-found"
  readonly property bool isActive: activeState === "active"
  readonly property string serviceState: {
    if (!probed) return "unknown"
    if (!installed) return "missing"
    if (subState === "failed" || activeState === "failed") return "failed"
    if (isActive) return "active"
    return "inactive"
  }

  readonly property string uptimeText: {
    if (uptimeSeconds < 0) return ""
    var rest = uptimeSeconds
    var days = Math.floor(rest / 86400)
    rest -= days * 86400
    var hours = Math.floor(rest / 3600)
    rest -= hours * 3600
    var minutes = Math.floor(rest / 60)
    if (days > 0) return days + "d " + hours + "h"
    if (hours > 0) return hours + "h " + minutes + "m"
    if (minutes > 0) return minutes + "m"
    return "just now"
  }

  // dd-префикс: тот же формат, что печатает сам прокси в логе.
  readonly property string telegramLink: {
    if (secret === "" || listenPort === "") return ""
    var host = (listenHost === "0.0.0.0" || listenHost === "::" || listenHost === "") ? "127.0.0.1" : listenHost
    return "tg://proxy?server=" + host + "&port=" + listenPort + "&secret=dd" + secret
  }

  readonly property color barForeground: bar ? bar.foreground : Commons.Color.foreground
  readonly property color stateColor: {
    if (serviceState === "active") return Commons.Color.accent
    if (serviceState === "failed") return bar ? bar.urgent : Commons.Color.urgent
    if (serviceState === "missing") return Qt.darker(barForeground, 2.2)
    if (serviceState === "inactive") return Qt.darker(barForeground, 1.55)
    return barForeground
  }

  readonly property string tooltipText: {
    var head = strings.t("tooltip.title")
    if (!probed) return head + " · " + strings.t("status.checking")
    if (serviceState === "missing") return head + " · " + strings.t("status.missing") + "\n" + strings.t("tooltip.hint")
    var status
    if (busy) status = strings.t("status.working").arg(busyVerb)
    else if (serviceState === "active") status = strings.t("status.active")
    else if (serviceState === "failed") status = strings.t("status.failed")
    else status = strings.t("status.inactive")
    if (!busy && isActive && uptimeText !== "") status += " · " + strings.t("tooltip.up").arg(uptimeText)
    return head + " · " + status + "\n" + strings.t("tooltip.hint")
  }

  // ---- Опрос статуса -------------------------------------------------------
  function refresh() {
    if (statusProc.running || busy) return
    statusProc.running = true
  }

  function applyStatus(output) {
    var props = ({})
    var lines = String(output || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i]
      var eq = line.indexOf("=")
      if (eq <= 0) continue
      props[line.substring(0, eq)] = line.substring(eq + 1)
    }
    activeState = String(props.ActiveState || "")
    subState = String(props.SubState || "")
    loadState = String(props.LoadState || "")
    unitFileState = String(props.UnitFileState || "")
    var up = parseInt(props.UptimeSeconds, 10)
    uptimeSeconds = isNaN(up) ? -1 : up
    parseExecStart(String(props.ExecStart || ""))
    probed = true
  }

  function parseExecStart(execStart) {
    var port = execStart.match(/--port[=\s]+([0-9]+)/)
    var sec = execStart.match(/--secret[=\s]+([0-9a-fA-F]{16,})/)
    var host = execStart.match(/--host[=\s]+([^;\s}]+)/)
    listenPort = port ? port[1] : ""
    secret = sec ? sec[1] : ""
    listenHost = host ? host[1] : "127.0.0.1"
  }

  // ---- Действия ------------------------------------------------------------
  function runAction(verb) {
    if (verb !== "start" && verb !== "stop" && verb !== "restart") return
    if (!installed || busy) return
    busy = true
    busyVerb = verb
    lastError = ""
    actionProc.command = ["systemctl", "--user", verb, root.serviceName]
    actionProc.running = true
  }

  function toggleService() {
    if (!installed || busy) return
    runAction(isActive ? "stop" : "start")
  }

  // Ссылку открывает xdg-open: tg:// уже зарегистрирован за Telegram Desktop.
  function openInTelegram() {
    if (telegramLink === "" || busy) return
    lastError = ""
    openProc.command = ["xdg-open", telegramLink]
    openProc.running = true
  }

  function openLogs() {
    if (!bar) return
    var cmd = "journalctl --user -u " + Util.shellQuote(root.serviceName) + " -f -n 200"
    bar.run("omarchy-launch-floating-terminal-with-presentation " + Util.shellQuote(cmd))
  }

  // ---- Popup-контракт (см. doopath.zapret) --------------------------------
  readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false
  readonly property bool popoutSwitchClosing: panelLoader.item ? panelLoader.item.popoutSwitchClosing === true : false

  function open() {
    refresh()
    if (panelLoader.item) panelLoader.item.open()
  }

  function close() {
    if (panelLoader.item) panelLoader.item.close()
  }

  function togglePanel() {
    if (panelLoader.item) panelLoader.item.toggle()
  }

  function closeForPopoutSwitch() {
    if (panelLoader.item) panelLoader.item.closeForPopoutSwitch()
  }

  function injectPanel() {
    var target = panelLoader.item
    if (!target) return
    if ("bar" in target) target.bar = root.bar
    if ("settings" in target) target.settings = root.settings
    if ("anchorItem" in target) target.anchorItem = button
    if ("hostWidget" in target) target.hostWidget = root
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  onBarChanged: injectPanel()
  onSettingsChanged: injectPanel()

  Process {
    id: statusProc
    command: ["bash", "-c",
      "systemctl --user show " + root.serviceName + " -p ActiveState,SubState,LoadState,UnitFileState,ActiveEnterTimestampMonotonic,ExecStart; "
      + "enter=$(systemctl --user show " + root.serviceName + " -p ActiveEnterTimestampMonotonic --value 2>/dev/null); "
      + "if [[ ${enter:-0} -gt 0 ]] && [[ -r /proc/uptime ]]; then "
      + "read -r up _ < /proc/uptime; echo UptimeSeconds=$(( ${up%.*} - enter/1000000 )); fi"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyStatus(text)
    }
    onExited: if (!root.probed) root.probed = true
  }

  Process {
    id: actionProc
    stdout: StdioCollector { id: actionOut; waitForEnd: true }
    stderr: StdioCollector { id: actionErr; waitForEnd: true }
    onExited: function(exitCode) {
      var err = String(actionErr.text || "").trim()
      var out = String(actionOut.text || "").trim()
      var verb = root.busyVerb
      root.busy = false
      if (exitCode !== 0) {
        if (err !== "") root.lastError = err
        else if (out !== "") root.lastError = out
        else root.lastError = "systemctl --user " + verb + " failed (exit " + exitCode + ")"
      } else {
        root.lastError = ""
      }
      root.busyVerb = ""
      root.refresh()
      root.broadcast("refresh")
    }
  }

  Process {
    id: openProc
    stdout: StdioCollector { id: openOut; waitForEnd: true }
    stderr: StdioCollector { id: openErr; waitForEnd: true }
    onExited: function(exitCode) {
      if (exitCode === 0) {
        root.lastError = ""
        return
      }
      var err = String(openErr.text || "").trim()
      root.lastError = err !== "" ? err : "xdg-open failed (exit " + exitCode + ")"
    }
  }

  Timer {
    // Не чаще одного опроса в 2.5 с.
    interval: 2500
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  Loader {
    id: panelLoader
    active: true
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: {
      root.injectPanel()
      Qt.callLater(root.injectPanel)
    }
  }

  IpcHandler {
    target: "doopath.tg-ws-proxy"

    function toggle(): void { root.toggleService() }
    function openInTelegram(): void { root.openInTelegram() }
    function refresh(): void { root.refresh() }
    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "\uf2c6"
    foreground: root.stateColor
    tooltipText: root.tooltipText

    onPressed: function(b) {
      if (b === Qt.RightButton) root.toggleService()
      else if (b === Qt.MiddleButton) root.runAction("restart")
      else root.togglePanel()
    }
  }
}
