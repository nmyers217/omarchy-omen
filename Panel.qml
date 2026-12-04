import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Panel {
  id: root
  moduleName: "nmyers217.omen"
  ipcTarget: "nmyers217.omen"
  manageIpc: false

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  readonly property string scriptPath: Qt.resolvedUrl("omen-stats.sh").toString().replace(/^file:\/\//, "")
  readonly property var profiles: ["power-saver", "balanced", "performance"]

  property var stats: ({})
  property string activeProfile: "balanced"
  property string ecProfile: ""
  property int profileIndex: 1
  property bool cursorActive: false
  property bool loaded: false

  readonly property string barReadout: String(setting("barReadout", "off") || "off")
  readonly property bool showBarLabel: barReadout !== "off" && !button.vertical
  readonly property real openPanelIndicatorWidth: showBarLabel ? button.glyphPaintedWidth : 0

  readonly property bool hasNvidia: String(stats.has_nvidia || "0") === "1"
  readonly property bool hasFans: String(stats.has_fans || "0") === "1"
  readonly property real gpuPower: Number(stats.gpu_power || 0)
  readonly property real gpuLimit: Number(stats.gpu_limit || 80)
  readonly property real gpuMaxLimit: Math.max(1, Number(stats.gpu_max_limit || 115))
  readonly property real powerFraction: Math.max(0, Math.min(1, gpuPower / gpuMaxLimit))
  readonly property bool maxFanOn: String(stats.fan_mode || "2") === "0"
  readonly property bool powerdOn: String(stats.powerd || "") === "active"

  readonly property string gpuHeading: {
    var raw = String(stats.gpu_name || "").replace(/[<>&]/g, "").trim().slice(0, 48)
    return raw.length > 0 ? ("NVIDIA " + raw) : strings.t("omen.gpu")
  }

  readonly property color powerBarColor: {
    if (gpuPower >= gpuMaxLimit * 0.82) return "#f7768e"
    if (gpuPower >= gpuMaxLimit * 0.60) return "#e0af68"
    return root.bar.foreground
  }

  function profileLabel(id) {
    if (id === "power-saver") return strings.t("omen.profile.powerSaver")
    if (id === "performance") return strings.t("omen.profile.performance")
    return strings.t("omen.profile.balanced")
  }

  function profileIcon(id) {
    if (id === "power-saver") return "󰌪"
    if (id === "performance") return "󰓅"
    return "󰾅"
  }

  function ecStatusText() {
    if (ecProfile) return strings.t("omen.ecSynced").arg(ecProfile.toUpperCase())
    return strings.t("omen.noEc")
  }

  function parseStats(raw) {
    var next = {}
    var lines = String(raw || "").split(/\r?\n/)
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i]
      var eq = line.indexOf("=")
      if (eq <= 0) continue
      var key = line.slice(0, eq).trim()
      var val = line.slice(eq + 1).trim()
      next[key] = val
    }
    if (Object.keys(next).length === 0) return
    stats = next
    loaded = true
    if (next.profile) {
      activeProfile = next.profile
      if (opened && !cursorActive) {
        var idx = profiles.indexOf(activeProfile)
        if (idx >= 0) profileIndex = idx
      }
    }
    ecProfile = next.ec_profile || ""
  }

  function refresh() {
    if (statsProc.running) return
    statsProc.command = [scriptPath]
    statsProc.running = true
  }

  function setProfile(profile) {
    if (!profile || actionProc.running) return
    actionProc.command = ["powerprofilesctl", "set", profile]
    actionProc.running = true
  }

  function toggleMaxFan() {
    if (actionProc.running) return
    var subcmd = maxFanOn ? "fan-auto" : "fan-max"
    actionProc.command = [
      "sh", "-c",
      "if [ -x /usr/local/bin/omen-ctl ]; then sudo -n /usr/local/bin/omen-ctl \"$1\" 2>/dev/null || pkexec /usr/local/bin/omen-ctl \"$1\"; else pkexec sh -c 'for f in /sys/devices/platform/hp-wmi/hwmon/hwmon*/pwm1_enable; do [ -w \"$f\" ] && printf \"%s\\n\" \"$1\" > \"$f\"; done' _ \"$2\"; fi",
      "_", subcmd, maxFanOn ? "2" : "0"
    ]
    actionProc.running = true
  }

  function togglePowerd() {
    if (actionProc.running) return
    var subcmd = powerdOn ? "powerd-off" : "powerd-on"
    var verb = powerdOn ? "stop" : "start"
    actionProc.command = [
      "sh", "-c",
      "if [ -x /usr/local/bin/omen-ctl ]; then sudo -n /usr/local/bin/omen-ctl \"$1\" 2>/dev/null || pkexec /usr/local/bin/omen-ctl \"$1\"; else pkexec systemctl \"$2\" nvidia-powerd; fi",
      "_", subcmd, verb
    ]
    actionProc.running = true
  }

  function cycleBarReadout() {
    var next = "off"
    if (barReadout === "off") next = "watts"
    else if (barReadout === "watts") next = "temp"
    root.settings = Object.assign({}, root.settings, { barReadout: next })
    if (root.bar && root.bar.shell) root.bar.shell.updateEntryInline(root.moduleName, root.settings)
    if (next !== "off") refresh()
  }

  function barLabelText() {
    if (!showBarLabel || !loaded) return ""
    if (barReadout === "watts" && hasNvidia) return Commons.I18n.formatNumber(Math.round(gpuPower)) + "W"
    if (barReadout === "temp" && hasNvidia) return Commons.I18n.formatNumber(Number(stats.gpu_temp || 0)) + "°"
    if (barReadout === "temp" && stats.cpu_temp) return Commons.I18n.formatNumber(Number(stats.cpu_temp)) + "°"
    return ""
  }

  function selectProfileByDelta(delta) {
    var n = profiles.length
    if (n === 0) return
    profileIndex = (profileIndex + delta + n) % n
  }

  function activateSelectedProfile() {
    if (profileIndex < 0 || profileIndex >= profiles.length) return
    setProfile(profiles[profileIndex])
  }

  function formatVram() {
    var used = Number(stats.gpu_vram_used || 0) / 1024
    var total = Number(stats.gpu_vram_total || 0) / 1024
    if (total <= 0) return "—"
    return Commons.I18n.formatNumber(used, 1) + " / " + Commons.I18n.formatNumber(total, 1) + " GiB"
  }

  ShellIpc {
    target: "nmyers217.omen"

    function open() { root.open() }
    function close() { root.close() }
    function show() { root.open() }
    function hide() { root.close() }
    function toggle() { root.toggle() }
  }

  onOpenedChanged: {
    if (opened) {
      refresh()
      var idx = profiles.indexOf(activeProfile)
      profileIndex = idx >= 0 ? idx : 1
      cursorActive = false
    }
  }

  Component.onCompleted: refresh()

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Process {
    id: statsProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.parseStats(text)
    }
  }

  Process {
    id: actionProc
    onExited: root.refresh()
  }

  Timer {
    interval: root.opened ? 2000 : 5000
    running: root.opened || root.showBarLabel
    repeat: true
    onTriggered: root.refresh()
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.profileIcon(root.activeProfile)
    labelText: root.barLabelText()
    slotSize: Style.bar.iconSlot * (root.showBarLabel ? 2 : 1)
    tooltipText: strings.t("omen.tooltip")
    onPressed: function(b) {
      if (b === Qt.RightButton) root.cycleBarReadout()
      else if (b === Qt.LeftButton) root.toggle()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(390))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      implicitHeight: column.implicitHeight
      onMoveRequested: function(dx, dy) {
        if (!root.cursorActive) { root.cursorActive = true; return }
        if (dx !== 0) root.selectProfileByDelta(dx)
        else if (dy !== 0) root.selectProfileByDelta(dy)
      }
      onActivateRequested: if (root.cursorActive) root.activateSelectedProfile()
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Column {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Style.space(14)

        // ---------- Hero: OMEN icon · title/EC state · live GPU wattage ----------
        Item {
          width: parent.width
          implicitHeight: Math.max(heroIcon.implicitHeight, heroLabels.implicitHeight, heroWatts.implicitHeight)

          Text {
            id: heroIcon
            textFormat: Text.PlainText
            text: root.profileIcon(root.activeProfile)
            color: root.bar.foreground
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.display
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
          }

          Column {
            id: heroLabels
            anchors.left: heroIcon.right
            anchors.leftMargin: Style.space(14)
            anchors.right: heroWatts.left
            anchors.rightMargin: Style.space(10)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)

            Text {
              text: strings.t("omen.title")
              textFormat: Text.PlainText
              color: root.bar.foreground
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.title
              font.bold: true
              elide: Text.ElideRight
              width: parent.width
            }

            Text {
              text: root.ecStatusText()
              textFormat: Text.PlainText
              color: Qt.darker(root.bar.foreground, 1.4)
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
              font.letterSpacing: 1.2
              elide: Text.ElideRight
              width: parent.width
            }
          }

          Text {
            id: heroWatts
            visible: root.hasNvidia
            textFormat: Text.PlainText
            text: root.loaded ? (Commons.I18n.formatNumber(Math.round(root.gpuPower)) + "W") : "—"
            color: root.bar.foreground
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.displayLarge
            font.bold: true
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
          }
        }

        // ---------- GPU wattage progress bar ----------
        Item {
          visible: root.hasNvidia
          width: parent.width
          implicitHeight: Style.space(8)

          Rectangle {
            id: barTrack
            anchors.fill: parent
            radius: height / 2
            color: Qt.rgba(root.bar.foreground.r, root.bar.foreground.g, root.bar.foreground.b, 0.12)
          }

          Rectangle {
            id: barFill
            anchors.left: barTrack.left
            anchors.verticalCenter: barTrack.verticalCenter
            height: barTrack.height
            radius: barTrack.radius
            color: root.powerBarColor
            width: Math.max(barTrack.height, barTrack.width * root.powerFraction)

            Behavior on width { NumberAnimation { duration: Style.duration(260); easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: Style.duration(220) } }
          }
        }

        // ---------- Performance Mode picker ----------
        Column {
          width: parent.width
          spacing: Style.space(8)

          PanelSectionHeader {
            text: strings.t("omen.performanceMode")
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
          }

          Row {
            id: profileRow
            width: parent.width
            spacing: Style.space(6)

            readonly property real cellWidth: (width - spacing * 2) / 3

            Repeater {
              model: root.profiles
              Button {
                required property var modelData
                required property int index
                width: profileRow.cellWidth
                iconText: root.profileIcon(String(modelData))
                iconSize: Style.font.title
                text: root.profileLabel(String(modelData))
                fontSize: Style.font.bodySmall
                foreground: root.bar.foreground
                fontFamily: root.bar.fontFamily
                horizontalPadding: Style.spacing.controlPaddingX
                verticalPadding: Style.spacing.controlPaddingY + Style.space(2)
                bordered: true
                active: root.activeProfile === String(modelData)
                hasCursor: root.cursorActive && root.profileIndex === index
                onClicked: root.setProfile(String(modelData))
                onHovered: function(h) {
                  if (h) {
                    root.cursorActive = true
                    root.profileIndex = index
                  }
                }
              }
            }
          }
        }

        PanelSeparator {
          visible: root.hasNvidia
          foreground: root.bar.foreground
        }

        // ---------- Live NVIDIA GPU & CPU telemetry ----------
        Column {
          visible: root.hasNvidia
          width: parent.width
          spacing: Style.space(8)

          PanelSectionHeader {
            text: root.gpuHeading
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
          }

          Row {
            width: parent.width
            spacing: Style.space(20)

            Column {
              width: (parent.width - parent.spacing) / 2
              spacing: Style.spacing.labelGap
              InfoPair {
                label: strings.t("omen.powerLimit")
                value: root.loaded
                  ? (Commons.I18n.formatNumber(Math.round(root.gpuLimit)) + " / " + Commons.I18n.formatNumber(Math.round(root.gpuMaxLimit)) + " W")
                  : "—"
              }
              InfoPair {
                label: strings.t("omen.clock")
                value: root.loaded ? (Commons.I18n.formatNumber(Number(root.stats.gpu_clock || 0)) + " MHz") : "—"
              }
              InfoPair {
                label: strings.t("omen.vram")
                value: root.loaded ? root.formatVram() : "—"
              }
              InfoPair {
                label: strings.t("omen.shaderCache")
                value: root.loaded ? String(root.stats.shader_cache || "—") : "—"
              }
            }

            Column {
              width: (parent.width - parent.spacing) / 2
              spacing: Style.spacing.labelGap
              InfoPair {
                label: strings.t("omen.util")
                value: root.loaded ? (Commons.I18n.formatNumber(Number(root.stats.gpu_util || 0)) + "%") : "—"
              }
              InfoPair {
                label: strings.t("omen.gpuTemp")
                value: root.loaded ? (Commons.I18n.formatNumber(Number(root.stats.gpu_temp || 0)) + "°C") : "—"
              }
              InfoPair {
                label: strings.t("omen.cpuTemp")
                value: root.loaded && root.stats.cpu_temp ? (Commons.I18n.formatNumber(Number(root.stats.cpu_temp)) + "°C") : "—"
              }
            }
          }
        }

        PanelSeparator {
          visible: root.hasFans || root.hasNvidia
          foreground: root.bar.foreground
        }

        // ---------- Cooling & Dynamic Boost ----------
        Column {
          visible: root.hasFans || root.hasNvidia
          width: parent.width
          spacing: Style.space(8)

          PanelSectionHeader {
            text: strings.t("omen.cooling")
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
          }

          Row {
            visible: root.hasFans
            width: parent.width
            spacing: Style.space(20)

            Column {
              width: (parent.width - parent.spacing) / 2
              InfoPair {
                label: strings.t("omen.fan1")
                value: root.loaded ? (Commons.I18n.formatNumber(Number(root.stats.fan1 || 0)) + " RPM") : "—"
              }
            }

            Column {
              width: (parent.width - parent.spacing) / 2
              InfoPair {
                label: strings.t("omen.fan2")
                value: root.loaded ? (Commons.I18n.formatNumber(Number(root.stats.fan2 || 0)) + " RPM") : "—"
              }
            }
          }

          Row {
            id: togglesRow
            width: parent.width
            spacing: Style.space(8)

            readonly property int visibleCount: (root.hasFans ? 1 : 0) + (root.hasNvidia ? 1 : 0)
            readonly property real buttonWidth: visibleCount > 1 ? (width - spacing) / 2 : width

            Button {
              visible: root.hasFans
              width: togglesRow.buttonWidth
              iconText: "󰈐"
              iconSize: Style.font.title
              text: strings.t("omen.fanMode") + ": " + (root.maxFanOn ? strings.t("omen.fanMax") : strings.t("omen.fanAuto"))
              fontSize: Style.font.bodySmall
              foreground: root.bar.foreground
              fontFamily: root.bar.fontFamily
              horizontalPadding: Style.spacing.controlPaddingX
              verticalPadding: Style.spacing.controlPaddingY + Style.space(2)
              bordered: true
              active: root.maxFanOn
              onClicked: root.toggleMaxFan()
            }

            Button {
              visible: root.hasNvidia
              width: togglesRow.buttonWidth
              iconText: "󱐋"
              iconSize: Style.font.title
              text: strings.t("omen.dynamicBoost") + ": " + (root.powerdOn ? strings.t("omen.on") : strings.t("omen.off"))
              fontSize: Style.font.bodySmall
              foreground: root.bar.foreground
              fontFamily: root.bar.fontFamily
              horizontalPadding: Style.spacing.controlPaddingX
              verticalPadding: Style.spacing.controlPaddingY + Style.space(2)
              bordered: true
              active: root.powerdOn
              onClicked: root.togglePowerd()
            }
          }
        }
      }
    }
  }

  component InfoPair: Row {
    property string label: ""
    property string value: ""

    width: parent.width
    spacing: Style.space(8)

    InfoLabel { text: label }
    Item {
      width: Math.max(0, parent.width - parent.children[0].implicitWidth - parent.children[2].implicitWidth - parent.spacing * 2)
      height: 1
    }
    InfoValue { text: value }
  }

  component InfoLabel: Text {
    textFormat: Text.PlainText
    color: root.bar.foreground
    opacity: 0.6
    font.family: root.bar.fontFamily
    font.pixelSize: Style.font.bodySmall
  }

  component InfoValue: Text {
    textFormat: Text.PlainText
    color: root.bar.foreground
    font.family: root.bar.fontFamily
    font.pixelSize: Style.font.bodySmall
  }
}
