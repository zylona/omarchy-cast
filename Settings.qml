import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
  id: root

  property var shell: null
  property var manifest: null
  property bool opened: false
  property bool closingFromHost: false
  property bool loading: false
  property bool saving: false
  property bool dependenciesReady: false
  property var dependencyChecks: []
  property string installCommand: ""
  property string aurNote: ""
  property string portValue: "6080"
  property string outputValue: ""
  property string presetValue: "original"
  property string authMode: "random"
  property string customPassword: ""
  property string maxViewersValue: "1"
  property string transportMode: "tls"
  property string message: ""
  property var outputOptions: []
  readonly property string cliPath: decodeURIComponent(Qt.resolvedUrl("scripts/omarchy-cast").toString().replace(/^file:\/\//, ""))

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  function t(key) { return strings.t(key) }
  function cliCommand(args) { return [cliPath].concat(args) }

  function open(payloadJson) {
    closingFromHost = false
    opened = true
    window.visible = true
    Qt.callLater(function() {
      if (settingsCard) settingsCard.forceActiveFocus()
    })
    refresh()
  }
  function close() {
    closingFromHost = true
    opened = false
    window.visible = false
    closingFromHost = false
  }
  function requestClose() {
    if (shell && typeof shell.hide === "function") shell.hide((manifest && manifest.id) || "io.github.zylona.omarchy-cast")
    else close()
  }
  function refresh() {
    loading = true
    doctorProc.running = true
    configProc.running = true
    monitorProc.running = true
    statusProc.running = true
  }
  function saveSettings() {
    if (saving || !portField.acceptableInput || !maxViewersField.acceptableInput || (authMode === "custom" && customPassword.length === 0)) return
    saving = true
    message = ""
    saveProc.payload = JSON.stringify({
      port: portField.text,
      output: outputValue,
      preset: presetValue,
      auth_mode: authMode,
      custom_password: customPassword,
      max_viewers: maxViewersField.text,
      tls_enabled: transportMode === "tls"
    })
    saveProc.stdinEnabled = true
    saveProc.command = cliCommand(["configure", "--stdin-json"])
    saveProc.running = true
  }
  function copyInstallCommand() {
    if (installCommand) Quickshell.execDetached(["wl-copy", "--sensitive", "--", installCommand])
  }
  function installDependencies() {
    if (installCommand) Quickshell.execDetached(["omarchy-launch-floating-terminal-with-presentation", installCommand])
  }
  function plain(value) { return String(value || "").replace(/[<>]/g, "") }

  Process {
    id: doctorProc
    command: root.cliCommand(["doctor"])
    stdout: StdioCollector { id: doctorOut; waitForEnd: true }
    onExited: function(code) {
      if (code !== 0) {
        root.dependenciesReady = false
        root.dependencyChecks = []
        root.installCommand = ""
        root.message = root.t("settings.doctor_failed")
        return
      }
      try {
        const data = JSON.parse(doctorOut.text)
        root.dependenciesReady = data.ready === true
        root.dependencyChecks = data.checks || []
        root.installCommand = data.installCommand || ""
        root.aurNote = data.aurHelperMissing ? root.t("settings.aur_helper_missing") : ""
      } catch (e) {
        root.dependenciesReady = false
        root.message = root.t("settings.doctor_failed")
      }
      root.loading = false
    }
  }
  Process {
    id: configProc
    command: root.cliCommand(["config"])
    stdout: StdioCollector { id: configOut; waitForEnd: true }
    onExited: function(code) {
      if (code !== 0) return
      try {
        const data = JSON.parse(configOut.text)
        root.portValue = String(data.port || 6080)
        root.outputValue = data.output || ""
        root.presetValue = data.preset || "original"
        root.authMode = data.auth_mode || "random"
        root.customPassword = data.custom_password || ""
        root.maxViewersValue = String(data.max_viewers || 1)
        root.transportMode = data.tls_enabled === false ? "http" : "tls"
      } catch (e) {}
    }
  }
  Process {
    id: monitorProc
    command: root.cliCommand(["monitors"])
    stdout: StdioCollector { id: monitorsOut; waitForEnd: true }
    onExited: function(code) {
      if (code !== 0) return
      try {
        const monitors = JSON.parse(monitorsOut.text)
        const options = [{ value: "", label: root.t("settings.output_auto") }]
        monitors.forEach(m => { if (m.name) options.push({ value: m.name, label: m.name }) })
        root.outputOptions = options
      } catch (e) { root.outputOptions = [{ value: "", label: root.t("settings.output_auto") }] }
    }
  }
  Process {
    id: statusProc
    command: root.cliCommand(["status"])
    stdout: StdioCollector { id: statusOut; waitForEnd: true }
    onExited: function(code) {
      if (code !== 0) return
      try {
        const data = JSON.parse(statusOut.text)
        if (data.running) root.message = root.t("settings.currently_running")
      } catch (e) {}
    }
  }
  Process {
    id: saveProc
    property string payload: ""
    command: []
    onStarted: {
      write(payload)
      payload = ""
      stdinEnabled = false
    }
    stdout: StdioCollector { id: saveOut; waitForEnd: true }
    stderr: StdioCollector { id: saveErr; waitForEnd: true }
    onExited: function(code) {
      root.saving = false
      root.message = code === 0 ? root.t("settings.saved") : root.plain(String(saveErr.text || root.t("settings.save_failed")).trim())
      root.refresh()
    }
  }

  PanelWindow {
    id: window
    color: "transparent"
    visible: false
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "io-github-zylona-omarchy-cast-settings"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    onVisibleChanged: {
      if (!visible && !root.closingFromHost && root.shell && typeof root.shell.hide === "function")
        root.shell.hide((root.manifest && root.manifest.id) || "io.github.zylona.omarchy-cast")
    }

    Rectangle {
      anchors.fill: parent
      color: Qt.rgba(0, 0, 0, 0.62)
      MouseArea {
        anchors.fill: parent
        onClicked: root.requestClose()
      }
    }

    Rectangle {
      id: settingsCard
      width: Math.min(620, window.width - Style.space(36))
      height: Math.min(560, window.height - Style.space(36))
      anchors.centerIn: parent
      radius: Style.cornerRadius
      color: Commons.Color.background
      border.color: Commons.Color.popups.border
      border.width: Style.normalBorderWidth
      clip: true
      focus: true
      Keys.priority: Keys.AfterItem
      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
          root.requestClose()
          event.accepted = true
        }
      }

      ScrollView {
        id: settingsScroll
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: settingsFooter.top
        anchors.margins: Style.space(18)
        anchors.bottomMargin: Style.space(10)
        clip: true
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

        Column {
          width: settingsScroll.availableWidth
          spacing: Style.space(12)

        PanelHero {
          title: root.t("settings.title")
          meta: root.t("settings.subtitle")
          detail: root.loading ? "…" : root.dependenciesReady ? "READY" : "SETUP"
          foreground: Commons.Color.popups.text
          iconComponent: Component {
            Text {
              textFormat: Text.PlainText
              text: root.dependenciesReady ? "󱒃" : "󰀪"
              color: root.dependenciesReady ? Commons.Color.accent : Commons.Color.warning
              font.family: Style.font.family
              font.pixelSize: Style.font.display
            }
          }
        }

        Rectangle {
          width: parent.width
          implicitHeight: dependencyContent.implicitHeight + Style.space(24)
          radius: Style.cornerRadius
          color: Commons.Color.popups.background
          border.color: Commons.Color.popups.border
          border.width: Style.normalBorderWidth
          Column {
            id: dependencyContent
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Style.space(12)
            spacing: Style.space(10)
            PanelSectionHeader { text: root.t("settings.dependencies"); foreground: Commons.Color.foreground }

            Text {
              textFormat: Text.PlainText
              text: root.dependenciesReady ? root.t("settings.dependencies_ready") : root.t("settings.dependencies_missing")
              color: root.dependenciesReady ? Commons.Color.accent : Commons.Color.warning
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              width: parent.width
              wrapMode: Text.Wrap
            }

            Column {
              width: parent.width
              spacing: Style.space(6)
              Repeater {
                model: root.dependencyChecks
                delegate: Row {
                  required property var modelData
                  width: parent.width
                  spacing: Style.space(8)
                  Text {
                    textFormat: Text.PlainText
                    text: modelData.available ? "󰄬" : "󰅙"
                    color: modelData.available ? Commons.Color.accent : Commons.Color.warning
                    font.family: Style.font.family
                    font.pixelSize: Style.font.body
                  }
                  Text {
                    textFormat: Text.PlainText
                    text: modelData.name + "  ·  " + modelData.package
                    color: Commons.Color.popups.text
                    font.family: Style.font.family
                    font.pixelSize: Style.font.body
                  }
                }
              }
            }

            Column {
              visible: !root.dependenciesReady
              width: parent.width
              spacing: Style.space(8)
              Text {
                textFormat: Text.PlainText
                text: root.t("settings.install_command")
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                font.bold: true
              }
              TextEdit {
                visible: root.installCommand !== ""
                width: parent.width
                height: Style.space(48)
                readOnly: true
                selectByMouse: true
                text: root.installCommand
                color: Commons.Color.popups.text
                selectionColor: Commons.Color.accent
                font.family: Style.font.family
                font.pixelSize: Style.font.body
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
                spacing: Style.space(8)
                Button {
                  text: root.t("settings.install_dependencies")
                  iconText: "󰏔"
                  bordered: true
                  foreground: Commons.Color.popups.text
                  accent: Commons.Color.accent
                  enabled: root.installCommand !== ""
                  onClicked: root.installDependencies()
                }
                Button {
                  text: root.t("settings.copy_install")
                  iconText: "󰆏"
                  bordered: true
                  foreground: Commons.Color.popups.text
                  accent: Commons.Color.accent
                  enabled: root.installCommand !== ""
                  onClicked: root.copyInstallCommand()
                }
                Button {
                  text: root.t("settings.check_again")
                  bordered: true
                  foreground: Commons.Color.popups.text
                  accent: Commons.Color.accent
                  onClicked: root.refresh()
                }
              }
            }
          }
        }

        Rectangle {
          width: parent.width
          implicitHeight: settingContent.implicitHeight + Style.space(24)
          radius: Style.cornerRadius
          color: Commons.Color.popups.background
          border.color: Commons.Color.popups.border
          border.width: Style.normalBorderWidth
          Column {
            id: settingContent
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Style.space(12)
            spacing: Style.space(12)
            PanelSectionHeader { text: root.t("settings.sharing"); foreground: Commons.Color.foreground }

            Row {
              width: parent.width
              spacing: Style.space(12)
              Column {
                width: (parent.width - Style.space(12)) / 2
                spacing: Style.space(6)
                Text { textFormat: Text.PlainText; text: root.t("settings.port"); color: Commons.Color.popups.text; font.pixelSize: Style.font.body; font.bold: true }
                TextField {
                  id: portField
                  width: parent.width
                  text: root.portValue
                  placeholderText: "6080"
                  validator: IntValidator { bottom: 1024; top: 65535 }
                  inputMethodHints: Qt.ImhDigitsOnly
                }
              }
              Dropdown {
                width: (parent.width - Style.space(12)) / 2
                label: root.t("settings.output")
                value: root.outputValue
                options: root.outputOptions
                showLabel: true
                onChanged: function(value) { root.outputValue = value }
              }
            }

            Row {
              width: parent.width
              spacing: Style.space(12)
              Column {
                width: (parent.width - Style.space(12)) / 2
                spacing: Style.space(6)
                Text { textFormat: Text.PlainText; text: root.t("settings.max_viewers"); color: Commons.Color.popups.text; font.pixelSize: Style.font.body; font.bold: true }
                TextField {
                  id: maxViewersField
                  width: parent.width
                  text: root.maxViewersValue
                  placeholderText: "1"
                  validator: IntValidator { bottom: 1; top: 8 }
                  inputMethodHints: Qt.ImhDigitsOnly
                }
              }
              Item { width: (parent.width - Style.space(12)) / 2; height: 1 }
            }

            Dropdown {
              width: parent.width
              label: root.t("settings.quality")
              value: root.presetValue
              options: [
                { value: "1K", label: root.t("preset.1k") },
                { value: "2K", label: root.t("preset.2k") },
                { value: "3K", label: root.t("preset.3k") },
                { value: "4K", label: root.t("preset.4k") },
                { value: "original", label: root.t("preset.original") }
              ]
              showLabel: true
              onChanged: function(value) { root.presetValue = value }
            }

            Dropdown {
              width: parent.width
              label: root.t("settings.authentication")
              value: root.authMode
              options: [
                { value: "random", label: root.t("settings.auth_random") },
                { value: "custom", label: root.t("settings.auth_custom") },
                { value: "none", label: root.t("settings.auth_none") }
              ]
              showLabel: true
              onChanged: function(value) { root.authMode = value }
            }

            Dropdown {
              width: parent.width
              label: root.t("settings.transport")
              value: root.transportMode
              options: [
                { value: "tls", label: root.t("settings.transport_tls") },
                { value: "http", label: root.t("settings.transport_http") }
              ]
              showLabel: true
              onChanged: function(value) { root.transportMode = value }
            }

            TextField {
              visible: root.authMode === "custom"
              width: parent.width
              text: root.customPassword
              placeholderText: root.t("settings.custom_password_placeholder")
              echoMode: TextInput.Normal
              onTextChanged: root.customPassword = text
            }

            Text {
              textFormat: Text.PlainText
              text: root.t("settings.auth_help") + "\n\n" + root.t(root.transportMode === "tls" ? "settings.tls_help" : "settings.http_warning")
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.Wrap
              width: parent.width
            }


            Text {
              textFormat: Text.PlainText
              text: root.t("settings.apply_next")
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              wrapMode: Text.Wrap
              width: parent.width
            }
          }
        }

        }
      }

      Column {
        id: settingsFooter
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Style.space(18)
        spacing: Style.space(8)

        Text {
          id: statusMessage
          visible: root.message !== ""
          textFormat: Text.PlainText
          text: root.message
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          width: parent.width
          wrapMode: Text.Wrap
        }

        Row {
          width: parent.width
          spacing: Style.space(8)
          Item { width: Math.max(0, parent.width - saveButton.implicitWidth - closeButton.implicitWidth - Style.space(8)); height: 1 }
          Button {
            id: saveButton
            text: root.saving ? root.t("settings.saving") : root.t("settings.save")
            iconText: "󰆓"
            active: true
            bordered: true
            foreground: Commons.Color.popups.text
            accent: Commons.Color.accent
            enabled: !root.saving && portField.acceptableInput && maxViewersField.acceptableInput && (root.authMode !== "custom" || root.customPassword.length > 0)
            onClicked: root.saveSettings()
          }
          Button {
            id: closeButton
            text: root.t("settings.close")
            bordered: true
            foreground: Commons.Color.popups.text
            accent: Commons.Color.accent
            onClicked: root.requestClose()
          }
        }
      }
    }
  }
}
