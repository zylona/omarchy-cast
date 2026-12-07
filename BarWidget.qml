import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "io.github.zylona.omarchy-cast"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool popupOpen: false
  property bool stateLoaded: false
  property bool dependenciesReady: false
  property bool doctorLoaded: false
  property bool checkingDependencies: false
  property var dependencyChecks: []
  property string installCommand: ""
  property string aurNote: ""
  property bool runningCast: false
  property bool busy: false
  property bool actionBusy: false
  property bool refreshPending: false
  property string selectedOutput: ""
  property string selectedPreset: "original"
  property bool debugEnabled: false
  property var shareLinks: []
  property string password: ""
  property string tlsFingerprint: ""
  property bool tlsEnabled: true
  property string authMode: "random"
  property string portText: "6080"
  property string portDraft: "6080"
  property string resolution: ""
  property int viewerCount: 0
  property int maxViewers: 1
  property string message: ""
  property string errorMessage: ""
  property bool copiedLink: false
  property bool ownedPortConflict: false
  property var outputs: []
  readonly property string cliPath: decodeURIComponent(Qt.resolvedUrl("scripts/omarchy-cast").toString().replace(/^file:\/\//, ""))
  readonly property var presetOptions: [
    { value: "1K", label: t("preset.1k") },
    { value: "2K", label: t("preset.2k") },
    { value: "3K", label: t("preset.3k") },
    { value: "4K", label: t("preset.4k") },
    { value: "original", label: t("preset.original") }
  ]
  readonly property var presetChips: [
    { value: "1K", label: "1K" },
    { value: "2K", label: "2K" },
    { value: "3K", label: "3K" },
    { value: "4K", label: "4K" },
    { value: "original", label: t("panel.original_short") }
  ]

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function t(key) { return strings.t(key) }
  function cliCommand(args) { return [cliPath].concat(args) }

  function close() { popupOpen = false }
  function openSettings() {
    popupOpen = false
    if (root.bar && root.bar.shell && typeof root.bar.shell.summon === "function") {
      if (root.bar.shell.summon("io.github.zylona.omarchy-cast", "{}")) return
    }
    Quickshell.execDetached(["/usr/bin/omarchy-shell", "shell", "summon", "io.github.zylona.omarchy-cast", "{}"])
  }
  function refresh() {
    if (statusProc.running) { refreshPending = true; return }
    refreshPending = false
    statusProc.running = true
    if (popupOpen || runningCast) monitorProc.running = true
  }
  function checkDependencies() {
    if (doctorProc.running) return
    checkingDependencies = true
    doctorProc.running = true
  }
  function installDependencies() {
    if (!installCommand || busy) return
    popupOpen = false
    Quickshell.execDetached(["omarchy-launch-floating-terminal-with-presentation", installCommand])
  }
  function applyStatus(text) {
    try {
      const data = JSON.parse(text)
      stateLoaded = true
      runningCast = data.running === true
      tlsEnabled = data.tlsEnabled === true
      portText = String(data.port || 6080)
      authMode = data.authMode || "random"
      viewerCount = Number(data.viewerCount || 0)
      maxViewers = Number(data.maxViewers || 1)
      if (!runningCast) portDraft = portText
      if (runningCast) {
        shareLinks = data.links || []
        password = data.password || ""
        tlsFingerprint = data.tlsFingerprint || ""
        selectedOutput = data.output || selectedOutput
        selectedPreset = data.preset || selectedPreset
        debugEnabled = data.debug === true
        resolution = data.resolution || ""
        if (!ownedPortConflict) errorMessage = ""
        message = errorMessage || t("status.running")
      } else {
        shareLinks = []
        password = ""
        tlsFingerprint = ""
        resolution = ""
        message = errorMessage || t("status.stopped")
      }
    } catch (e) {
      stateLoaded = true
      errorMessage = t("status.unavailable")
      message = errorMessage
    }
  }
  function toggleFromBar(mouseButton) {
    if (mouseButton === Qt.RightButton) {
      openSettings()
      return
    }
    if (popupOpen) { popupOpen = false; return }
    popupOpen = true
    refresh()
    if (!doctorLoaded && !doctorProc.running) checkDependencies()
  }
  function runStart() {
    if (busy || runningCast) return
    errorMessage = ""
    ownedPortConflict = false
    busy = true
    message = t("status.starting")
    startProc.command = cliCommand(["start", "--output", selectedOutput, "--preset", selectedPreset])
    startProc.running = true
  }
  function runStop() {
    if (busy || actionBusy) return
    busy = true
    message = t("status.stopping")
    stopProc.running = true
  }
  function runForcePortCleanup() {
    if (busy || !ownedPortConflict) return
    busy = true
    message = t("status.port_cleanup")
    forcePortProc.command = cliCommand(["force-close-owned", "--port", portText])
    forcePortProc.running = true
  }
  function setOutput(value) {
    selectedOutput = value
    if (runningCast && !actionBusy) {
      actionBusy = true
      actionProc.command = cliCommand(["set-output", value])
      actionProc.running = true
    }
  }
  function setPreset(value) {
    selectedPreset = value
    if (runningCast && !actionBusy) {
      actionBusy = true
      actionProc.command = cliCommand(["set-preset", value])
      actionProc.running = true
    }
  }
  function setDebug(value) {
    debugEnabled = value
    if (runningCast && !actionBusy) {
      actionBusy = true
      actionProc.command = cliCommand(["set-debug", value ? "on" : "off"])
      actionProc.running = true
    }
  }
  function savePort() {
    if (runningCast || actionBusy) return
    actionBusy = true
    portProc.command = cliCommand(["set-port", portDraft])
    portProc.running = true
  }
  function copyLinks() {
    if (!shareLinks.length) return
    Quickshell.execDetached(["wl-copy", "--sensitive", "--", shareLinks.join("\n")])
    copiedLink = true
  }

  Component.onCompleted: {
    checkDependencies()
    refresh()
  }

  Process {
    id: doctorProc
    command: root.cliCommand(["doctor"])
    stdout: StdioCollector { id: doctorOut; waitForEnd: true }
    onExited: function(code) {
      root.checkingDependencies = false
      root.doctorLoaded = true
      if (code !== 0) {
        root.dependenciesReady = false
        root.installCommand = ""
        root.aurNote = ""
        return
      }
      try {
        const data = JSON.parse(doctorOut.text)
        root.dependenciesReady = data.ready === true
        root.dependencyChecks = data.checks || []
        root.installCommand = data.installCommand || ""
        root.aurNote = data.aurHelperMissing ? root.t("panel.aur_helper_missing") : ""
      } catch (e) { root.dependenciesReady = false }
    }
  }

  Process {
    id: statusProc
    command: root.cliCommand(["status"])
    stdout: StdioCollector { id: statusOut; waitForEnd: true }
    onExited: function(code) {
      if (code === 0) root.applyStatus(statusOut.text)
      else {
        root.stateLoaded = true
        root.errorMessage = root.t("status.cli_missing")
        root.message = root.errorMessage
      }
      if (root.refreshPending) Qt.callLater(root.refresh)
    }
  }
  Process {
    id: monitorProc
    command: root.cliCommand(["monitors"])
    stdout: StdioCollector { id: monitorOut; waitForEnd: true }
    onExited: function(code) {
      if (code !== 0) return
      try {
        const data = JSON.parse(monitorOut.text)
        root.outputs = data.map(m => m.name).filter(n => !!n)
        if (!root.selectedOutput && root.outputs.length) root.selectedOutput = root.outputs[0]
      } catch (e) { root.outputs = [] }
    }
  }
  Process {
    id: startProc
    command: []
    stdout: StdioCollector { id: startOut; waitForEnd: true }
    stderr: StdioCollector { id: startErr; waitForEnd: true }
    onExited: function(code) {
      root.busy = false
      if (code !== 0) {
        try {
          const result = JSON.parse(startOut.text)
          if (result.code === "port-conflict") {
            const owners = (result.owners || []).map(item => item.name + " (PID " + item.pid + ")").join(", ")
            root.ownedPortConflict = result.ownedOnly === true
            root.errorMessage = root.ownedPortConflict
              ? root.t("status.port_owned").arg(result.port).arg(owners || "Omarchy Cast")
              : root.t("status.port_external").arg(result.port).arg(owners || root.t("status.port_unknown"))
          } else {
            root.errorMessage = String(startErr.text || startOut.text || root.t("status.start_failed")).trim()
          }
        } catch (e) {
          root.errorMessage = String(startErr.text || startOut.text || root.t("status.start_failed")).trim()
        }
      }
      root.refresh()
    }
  }
  Process {
    id: forcePortProc
    command: []
    stdout: StdioCollector { id: forcePortOut; waitForEnd: true }
    stderr: StdioCollector { id: forcePortErr; waitForEnd: true }
    onExited: function(code) {
      root.busy = false
      if (code !== 0) {
        root.errorMessage = String(forcePortErr.text || forcePortOut.text || root.t("status.port_cleanup_failed")).trim()
        root.refresh()
        return
      }
      root.runningCast = false
      root.ownedPortConflict = false
      root.errorMessage = ""
      root.runStart()
    }
  }

  Process {
    id: stopProc
    command: root.cliCommand(["stop", "--quiet"])
    stdout: StdioCollector { id: stopOut; waitForEnd: true }
    stderr: StdioCollector { id: stopErr; waitForEnd: true }
    onExited: function(code) {
      root.busy = false
      if (code !== 0) {
        try {
          const result = JSON.parse(stopOut.text)
          if (result.code === "port-conflict") {
            const owners = (result.owners || []).map(item => item.name + " (PID " + item.pid + ")").join(", ")
            root.ownedPortConflict = result.ownedOnly === true
            root.errorMessage = root.ownedPortConflict
              ? root.t("status.port_owned").arg(result.port).arg(owners || "Omarchy Cast")
              : root.t("status.port_external").arg(result.port).arg(owners || root.t("status.port_unknown"))
          } else {
            root.errorMessage = String(stopErr.text || root.t("status.stop_failed")).trim()
          }
        } catch (e) {
          root.errorMessage = String(stopErr.text || root.t("status.stop_failed")).trim()
        }
      }
      root.refresh()
    }
  }
  Process {
    id: actionProc
    command: []
    stderr: StdioCollector { id: actionErr; waitForEnd: true }
    onExited: function(code) {
      root.actionBusy = false
      if (code !== 0) root.errorMessage = String(actionErr.text || root.t("status.action_failed")).trim()
      root.refresh()
    }
  }
  Process {
    id: portProc
    command: []
    stderr: StdioCollector { id: portErr; waitForEnd: true }
    onExited: function(code) {
      root.actionBusy = false
      if (code !== 0) root.errorMessage = String(portErr.text || root.t("status.port_failed")).trim()
      else root.message = root.t("status.port_saved")
      root.refresh()
    }
  }
  Timer {
    interval: 1800
    repeat: true
    running: root.popupOpen || root.runningCast || root.busy
    onTriggered: root.refresh()
  }
  Timer {
    interval: 1800
    repeat: false
    running: root.copiedLink
    onTriggered: root.copiedLink = false
  }
  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰄘"
    active: root.runningCast
    activeColor: root.runningCast ? Commons.Color.urgent : Commons.Color.warning
    tooltipText: root.runningCast ? root.t("bar.tooltip_active") : (!root.dependenciesReady && root.doctorLoaded ? root.t("bar.tooltip_missing") : root.t("bar.tooltip_idle"))
    onPressed: function(mouseButton) { root.toggleFromBar(mouseButton) }
  }

  PopupCard {
    id: popup
    anchorItem: button
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(420))
    contentHeight: popup.fittedContentHeight(contentColumn.implicitHeight, Style.space(680))

    Flickable {
      id: contentFlick
      anchors.fill: parent
      contentWidth: width
      contentHeight: contentColumn.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      flickableDirection: Flickable.VerticalFlick
      interactive: contentHeight > height

      Column {
        id: contentColumn
        width: contentFlick.width
      spacing: Style.space(10)

        PanelHero {
          width: parent.width
          title: !root.dependenciesReady ? root.t("panel.title_missing") : root.runningCast ? root.t("panel.title_active") : root.busy ? root.t("panel.title_starting") : root.t("panel.title_idle")
          meta: root.runningCast
            ? root.t("panel.live_meta").arg(root.selectedOutput).arg(root.resolution || root.t("panel.source_size"))
            : (!root.dependenciesReady ? root.t("panel.dependencies_missing") : root.t("panel.idle_meta"))
          detail: ""
          foreground: Commons.Color.popups.text
          fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
          iconComponent: Component {
            Text {
              textFormat: Text.PlainText
              text: "󰄘"
              color: root.runningCast ? Commons.Color.urgent : (!root.dependenciesReady ? Commons.Color.warning : Commons.Color.popups.text)
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.display
            }
          }
        }

        PanelSeparator { width: parent.width; foreground: root.bar ? root.bar.barForeground : Commons.Color.foreground }

        Text {
          visible: root.busy || root.errorMessage !== "" || (!root.runningCast && root.message !== "")
          textFormat: Text.PlainText
          text: root.busy ? root.message : (root.errorMessage || root.message)
          color: root.errorMessage !== "" ? Commons.Color.urgent : Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          wrapMode: Text.Wrap
          width: parent.width
        }

        Column {
          visible: !root.dependenciesReady
          width: parent.width
          spacing: Style.space(8)
          Row {
            width: parent.width
            spacing: Style.space(8)
            Text {
              width: parent.width - dependencyRefreshButton.width - parent.spacing
              textFormat: Text.PlainText
              text: root.t("panel.dependencies")
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              font.bold: true
              verticalAlignment: Text.AlignVCenter
            }
            Button {
              id: dependencyRefreshButton
              width: Style.space(38)
              text: ""
              iconText: "󰑐"
              iconSpinning: root.checkingDependencies
              bordered: true
              foreground: Commons.Color.popups.text
              accent: Commons.Color.accent
              enabled: !root.checkingDependencies
              Accessible.name: root.t("panel.refresh")
              onClicked: root.checkDependencies()
            }
          }
          Repeater {
            model: root.dependencyChecks.filter(item => !item.available)
            delegate: Text {
              required property var modelData
              textFormat: Text.PlainText
              text: "• " + modelData.name + " (" + modelData.package + ")"
              color: Commons.Color.warning
              font.family: Style.font.family
              font.pixelSize: Style.font.body
            }
          }
          TextEdit {
            visible: root.installCommand !== ""
            width: parent.width
            height: Math.max(Style.space(40), contentHeight + Style.space(8))
            readOnly: true
            selectByMouse: true
            text: root.installCommand
            color: Commons.Color.popups.text
            selectionColor: Commons.Color.accent
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            wrapMode: TextEdit.WrapAnywhere
          }
          Text {
            visible: root.aurNote !== ""
            textFormat: Text.PlainText
            text: root.aurNote
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.Wrap
            width: parent.width
          }
          Row {
            width: parent.width
            spacing: Style.space(8)
            Button {
              width: (parent.width - parent.spacing) / 2
              text: root.t("panel.install_dependencies")
              iconText: "󰏔"
              bordered: true
              foreground: Commons.Color.popups.text
              accent: Commons.Color.accent
              enabled: root.installCommand !== ""
              onClicked: root.installDependencies()
            }
            Button {
              width: (parent.width - parent.spacing) / 2
              text: root.t("panel.copy_install")
              iconText: "󰆏"
              bordered: true
              foreground: Commons.Color.popups.text
              accent: Commons.Color.accent
              enabled: root.installCommand !== ""
              onClicked: Quickshell.execDetached(["wl-copy", "--sensitive", "--", root.installCommand])
            }
          }
        }

        Column {
          visible: root.runningCast
          width: parent.width
          spacing: Style.space(10)

          Column {
            width: parent.width
            spacing: Style.space(4)
            Text { textFormat: Text.PlainText; text: root.t("panel.viewers").arg(root.viewerCount).arg(root.maxViewers); color: Commons.Color.popups.text; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
            Text { textFormat: Text.PlainText; text: root.t("panel.addresses"); color: Commons.Color.popups.text; font.family: Style.font.family; font.pixelSize: Style.font.body; font.bold: true }
            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: root.authMode === "none" ? root.t("panel.no_password")
                : root.authMode === "custom" ? root.t("panel.session_password").arg(root.password)
                : root.t("panel.session_code").arg(root.password)
              color: root.authMode === "none" ? Commons.Color.accent : Commons.Color.urgent
              font.family: Style.font.family
              font.pixelSize: Style.font.subtitle
              font.bold: true
              wrapMode: Text.WrapAnywhere
            }
          }

          Rectangle {
            width: parent.width
            implicitHeight: linkColumn.implicitHeight + Style.space(16)
            radius: Style.cornerRadius
            color: Commons.Color.popups.background
            border.color: Commons.Color.popups.border
            border.width: Style.normalBorderWidth
            Column {
              id: linkColumn
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.space(8)
              spacing: Style.space(5)
              Repeater {
                model: root.shareLinks
                delegate: Text {
                  required property var modelData
                  width: linkColumn.width
                  textFormat: Text.PlainText
                  text: String(modelData)
                  color: Commons.Color.popups.text
                  font.family: Style.font.family
                  font.pixelSize: Style.font.bodySmall
                  wrapMode: Text.WrapAnywhere
                  elide: Text.ElideNone
                }
              }
            }
          }

          Column {
            visible: root.tlsEnabled && root.tlsFingerprint !== ""
            width: parent.width
            spacing: Style.space(4)
            Text {
              textFormat: Text.PlainText
              text: root.t("panel.certificate_fingerprint")
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
              font.bold: true
            }
            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: root.tlsFingerprint
              color: Commons.Color.accent
              font.family: "monospace"
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.WrapAnywhere
            }
            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: root.t("panel.verify_certificate")
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.Wrap
            }
          }

          Column {
            width: parent.width
            spacing: Style.space(5)
            Row {
              width: parent.width
              Text {
                width: parent.width - viewerCountLabel.implicitWidth
                textFormat: Text.PlainText
                text: root.t("panel.quality")
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                font.bold: true
              }
              Text {
                id: viewerCountLabel
                text: root.t("panel.viewers").arg(root.viewerCount).arg(root.maxViewers)
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                verticalAlignment: Text.AlignVCenter
              }
            }
          }

          Row {
            width: parent.width
            spacing: Style.space(6)
            ButtonGroup {
              width: parent.width - infoButton.width - parent.spacing
              options: root.presetChips
              value: root.selectedPreset
              foreground: Commons.Color.popups.text
              accent: Commons.Color.accent
              fontFamily: Style.font.family
              fontSize: Style.font.bodySmall
              onChanged: function(value) { root.setPreset(value) }
            }
            Button {
              id: infoButton
              width: Style.space(62)
              text: "Debug"
              active: root.debugEnabled
              bordered: true
              foreground: root.debugEnabled ? Commons.Color.accent : Commons.Color.popups.text
              accent: Commons.Color.accent
              onClicked: root.setDebug(!root.debugEnabled)
            }
          }
        }

        Row {
          width: parent.width
          spacing: Style.space(8)
          Button {
            id: settingsButton
            text: root.t("panel.settings")
            iconText: "󰒓"
            bordered: true
            foreground: Commons.Color.popups.text
            accent: Commons.Color.accent
            onClicked: root.openSettings()
          }
          Button {
            visible: root.runningCast
            text: root.copiedLink ? root.t("panel.copied") : root.t("panel.copy_link")
            iconText: "󰆏"
            bordered: true
            foreground: Commons.Color.popups.text
            accent: Commons.Color.accent
            onClicked: root.copyLinks()
          }
        }

        Row {
          visible: root.runningCast
          width: parent.width
          Button {
            id: stopButton
            width: parent.width
            text: root.t("panel.stop")
            iconText: "󰓛"
            iconSpinning: root.busy
            bordered: true
            foreground: Commons.Color.urgent
            accent: Commons.Color.urgent
            enabled: !root.busy
            onClicked: root.runStop()
          }
        }

        Text {
          visible: root.runningCast
          textFormat: Text.PlainText
          text: root.t("panel.readonly_firewall").arg(root.portText)
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.Wrap
          width: parent.width
        }

        Text {
          visible: root.runningCast && !root.tlsEnabled
          textFormat: Text.PlainText
          text: root.t("panel.http_active_warning")
          color: Commons.Color.warning
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.Wrap
          width: parent.width
        }

        Text {
          visible: root.runningCast && root.tlsEnabled
          textFormat: Text.PlainText
          text: root.t("panel.https_active_notice")
          color: Commons.Color.accent
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.Wrap
          width: parent.width
        }

        Text {
          visible: !root.runningCast && root.dependenciesReady && !root.tlsEnabled
          width: parent.width
          textFormat: Text.PlainText
          text: root.t("panel.http_start_warning")
          color: Commons.Color.warning
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          elide: Text.ElideRight
        }

        Text {
          visible: !root.runningCast && root.dependenciesReady && root.tlsEnabled
          width: parent.width
          textFormat: Text.PlainText
          text: root.t("panel.https_start_notice")
          color: Commons.Color.accent
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          elide: Text.ElideRight
        }

        Row {
          visible: !root.runningCast
          width: parent.width
          spacing: Style.space(8)
          Button {
            visible: !root.runningCast && root.dependenciesReady
            width: parent.width
            text: root.errorMessage ? root.t("panel.retry") : (root.tlsEnabled ? root.t("panel.start_https") : root.t("panel.start_http"))
            iconText: "󰄘"
            iconSpinning: root.busy
            bordered: true
            foreground: Commons.Color.popups.text
            accent: Commons.Color.accent
            enabled: !root.busy
            onClicked: root.runStart()
          }
          Button {
            visible: !root.runningCast && !root.dependenciesReady
            width: parent.width
            text: root.t("panel.open_settings")
            iconText: "󰒓"
            bordered: true
            foreground: Commons.Color.popups.text
            accent: Commons.Color.accent
            onClicked: root.openSettings()
          }
        }

        Row {
          visible: root.ownedPortConflict
          width: parent.width
          Button {
            width: parent.width
            text: root.t("panel.force_close_retry")
            iconText: "󰁪"
            iconSpinning: root.busy
            bordered: true
            foreground: Commons.Color.urgent
            accent: Commons.Color.urgent
            enabled: !root.busy
            onClicked: root.runForcePortCleanup()
          }
        }
      }
    }
  }
}
