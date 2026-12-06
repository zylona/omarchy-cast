# Omarchy Cast

**Browser-based, local-network screen sharing for Omarchy and Hyprland.** Start a session from the Omarchy bar, share a link, and let viewers watch in a modern browser. Viewers do not install an application, extension, or driver.

Omarchy Cast is optimized for quick, short-lived sharing on a trusted local network. The service runs only after the sender starts it, and the bar icon clearly marks an active session. HTTPS is the default; HTTP is available only after the sender explicitly opts in through Settings.

[简体中文](README.zh-CN.md)

## What it does

Omarchy Cast is designed for presentations, meetings, lectures, and screen demonstrations. It captures one selected Hyprland output and streams it over the local network. The receiver is a small bilingual web page backed by noVNC.

- Start and stop sharing from an Omarchy bar widget.
- Connect directly over the LAN; no cloud account, relay, tunnel, or internet connection is used.
- Use a browser on Windows, Linux, or another device; no receiver-side installation is required.
- Share read-only: remote keyboard and pointer input are disabled.
- Choose random session password, persistent custom password, or no password.
- Set the simultaneous viewer limit from **1 to 8** (default **1**). Full sessions reject new viewers without disconnecting existing viewers.
- Choose sender-side quality presets: **1K, 2K, 3K, 4K, Original**.
- See active viewer count, connection links, shared display, and service status in the bar panel.
- Configure the service port, default display, quality, authentication, and viewer limit in a separate settings window.
- The receiver page is available in English and Simplified Chinese.

Omarchy Cast is a screen viewer, not a remote desktop. It does not provide remote control, file transfer, or clipboard sharing.

## How it works

```text
Hyprland output
      │ Wayland capture
      ▼
   WayVNC ── RFB on 127.0.0.1:5900 (or an automatically selected loopback port if occupied)
      ▲
      │ authenticated proxy
 Websockify ── HTTPS + WSS by default; HTTP + WebSocket by explicit opt-in
      │
      ├── static receiver page and noVNC client
      └── browser viewers (up to the configured limit)
```

WayVNC captures and encodes the screen. Websockify serves the receiver page and proxies browser WebSocket traffic to WayVNC. noVNC decodes and displays the RFB stream in the browser. The plugin runs its session manager directly from the installed plugin directory and manages dependencies, settings, credentials, and session lifecycle.

The receiver page can load before authentication, but the screen stream requires the selected session authentication. Each authenticated viewer atomically claims a server-side slot. Disconnecting releases that slot. When all slots are occupied, the receiver gets a specific “viewer limit reached” message.

## Project status

The MVP is implemented and has been installed on an Omarchy/Hyprland test VM. Direct LAN browser viewing, authentication, read-only capture, fullscreen viewing, settings, and manual visual acceptance have been exercised. Two-browser concurrent viewing has also passed manual acceptance on the VM. Broader capacity and slow-client behavior are not yet characterized.

The viewer limit defaults to one. Higher limits increase sender work and outbound network traffic; actual capacity depends on screen activity, encoding quality, host hardware, and network conditions. The 1–8 setting is a configurable cap, not a performance guarantee.

See [the acceptance log](docs/acceptance.md), [architecture notes](docs/architecture.md), and [MVP requirements](docs/requirements.md) for implementation and verification details.

## Requirements

### Sender

- Omarchy running Hyprland on a supported wlroots-based Wayland session.
- Wayland and Hyprland session environment available when sharing starts.
- Python 3, `wayvnc`, `novnc`, `websockify`, `openssl`, and `wl-clipboard`.
- A modern browser is useful for local receiver testing, but is not required on the sender if another device will view the stream.

### Receiver

- A current browser such as Chrome, Chromium, or Microsoft Edge.
- Network access to the sender's IP address and configured TCP port.
- No installed app, browser extension, plugin, or administrator access is required.

The Arch packages `novnc` and `websockify` may be provided through the AUR depending on the package source configured on your system. The plugin checks for required components and displays an install command when something is missing.

## Install

Install and enable the plugin from the marketplace:

```sh
omarchy plugin add https://github.com/zylona/omarchy-cast.git --enable
```

The plugin checks its sender dependencies and shows a copyable install command if anything is missing. It runs its bundled CLI directly, so no separate CLI registration, `PATH` change, or installer step is required. Install the packages manually with `yay` if preferred:

```sh
yay -S --needed wayvnc novnc websockify openssl wl-clipboard
```

For development from a local checkout, link the checkout into the plugin directory:

```sh
git clone https://github.com/zylona/omarchy-cast.git
cd omarchy-cast
./scripts/install.sh
```

The script links this checkout under `~/.config/omarchy/plugins/io.github.zylona.omarchy-cast` and enables it. It does not install system packages or create a command in `~/.local/bin`.

## Uninstall

For a local checkout installation, stop sharing and remove its plugin link:

```sh
./scripts/uninstall.sh
```

For a marketplace installation, remove the plugin with:

```sh
omarchy plugin remove io.github.zylona.omarchy-cast
```

Uninstall keeps the user's settings and logs. To remove them too, delete `~/.config/omarchy-cast` and `~/.local/state/omarchy-cast` yourself.

## Use

1. Open the **Cast** icon on the Omarchy bar.
2. HTTPS is selected by default. The card shows an encryption notice and **Start over HTTPS**. To use plaintext HTTP, first select HTTP in Settings; the card then shows a warning and **Start over HTTP**. Sharing starts only when you press the matching button.
3. Share one of the direct LAN links shown in the card.
4. Viewers open the link in their browser. For HTTPS, browsers show a warning for the session's self-signed certificate. Before the password form appears, viewers must obtain the sender's SHA-256 fingerprint through a separate trusted channel, compare it with the certificate details shown by the browser, and confirm the comparison. In HTTP mode, selected explicitly in Settings, the link can prefill the password. Viewers can use the browser's own fullscreen control; the receiver does not provide remote input.
5. The panel shows active viewers and the configured maximum. Use **Stop sharing** to end the session and invalidate its session credential.

Right-click the bar icon or use **Settings** to configure persistent defaults. The default service port is **6080**. Changing the port takes effect on the next session. The active session continues to use the settings with which it was started.

### Authentication modes

- **Random password:** a new six-digit code is generated for each session.
- **Custom password:** a persistent user-configured password. No character set or length restriction is imposed; it must not be empty. The settings field displays the value as entered.
- **No password:** viewers with network access can attempt to connect, subject to the same viewer limit.

The base receiver page is public on the LAN. Screen data is protected by the configured authentication mode and viewer limit. Stop the session when finished.

### Quality presets

The presets change the sender-side RFB quality and compression preferences. They do **not** change the physical display resolution or guarantee a particular pixel size. **Original** requests the highest available quality at the source framebuffer resolution. The browser scales the framebuffer to fit and centers it without cropping. The sender can change quality during a session; connected receivers apply the update without reconnecting.

### Network and firewall

The service listens on the configured TCP port, default **6080**. Allow inbound TCP access to that port on the sender if the local firewall blocks the receiver. Omarchy Cast reports the port but does not add, remove, or modify firewall rules. Use the direct LAN address shown by the plugin; this project does not use a tunnel or relay.

## Security and privacy

- WayVNC listens on loopback and runs with remote input disabled.
- Omarchy Cast is intended for brief presentations on a trusted local network. HTTPS is the default and encrypts the password and screen stream in transit. Each session uses a self-signed certificate, so browsers show their normal certificate warning.
- A saved HTTP value from an older release that defaulted to HTTP is treated as HTTPS on upgrade. Select HTTP again in Settings to explicitly opt in.
- Before revealing the password form, the HTTPS receiver page requires viewers to confirm that they obtained the sender's SHA-256 fingerprint through a separate trusted channel and compared it with the browser's certificate details. The app cannot inspect the browser's certificate details itself; the checkbox records the viewer's manual confirmation. If the fingerprints differ or cannot be checked, do not continue.
- HTTP is unencrypted and available only after the sender explicitly selects it in Settings. The sender labels the start action and warns before and during the session. Other devices on the network may observe the password and screen stream.
- In HTTP mode, the password can be placed in the URL fragment for convenience. Browsers do not send fragments in the initial page request; the receiver submits the password only when the viewer presses Connect. The later WebSocket authentication and screen stream remain unencrypted.
- In an in-person meeting, viewers may recognize the shared content by looking at the sender's display. This identifies the presentation content, but does not authenticate the network connection or certificate; the HTTPS fingerprint check is still required.
- Custom passwords are stored in the user's Omarchy Cast configuration with private file permissions. Use a short-lived random password when appropriate for a meeting.
- A no-password session allows any reachable device to try to watch, up to the configured limit.
- The app does not set firewall rules, create tunnels, or expose a cloud endpoint.

## Configuration and diagnostics

Persistent settings are stored in:

```text
~/.config/omarchy-cast/config.json
```

Persistent session metadata and logs are stored under `~/.local/state/omarchy-cast/`. Short-lived credentials, TLS certificates, and the staged receiver page (including noVNC links and live quality state) are stored under `$XDG_RUNTIME_DIR/omarchy-cast/` and removed when the session stops. The plugin installation directory remains unchanged while sharing. Useful CLI commands include:

```sh
~/.config/omarchy/plugins/io.github.zylona.omarchy-cast/scripts/omarchy-cast status
~/.config/omarchy/plugins/io.github.zylona.omarchy-cast/scripts/omarchy-cast config
~/.config/omarchy/plugins/io.github.zylona.omarchy-cast/scripts/omarchy-cast doctor
~/.config/omarchy/plugins/io.github.zylona.omarchy-cast/scripts/omarchy-cast stop
```

The settings window is the recommended way to change the port, output, quality, authentication mode, custom password, viewer limit, and HTTPS/HTTP transport. The `doctor` command reports missing dependencies. Logs are written to `~/.local/state/omarchy-cast/logs/`; WayVNC and Websockify logs rotate at 2 MiB and retain at most three backups.

## Development

```text
manifest.json           Omarchy plugin manifest (repository root)
BarWidget.qml           Omarchy / Quickshell bar widget
Settings.qml            Settings panel
i18n/                   English and Simplified Chinese UI strings
scripts/omarchy-cast    Session lifecycle and configuration CLI
scripts/cast_auth.py    Websockify token authentication and viewer slots
scripts/reject_viewer.py RFB response used for the full-viewer message
web/                    Receiver page
docs/                   Requirements, architecture, and acceptance notes
```

The screen capture and RFB transport are delegated to WayVNC. The browser RFB client is noVNC. Project-specific code focuses on the Omarchy interface, session handling, authentication, viewer limits, and receiver presentation.

## License

Omarchy Cast is distributed under the [MIT License](LICENSE).
