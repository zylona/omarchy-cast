# Initial architecture

## Prototype components

- **WayVNC** captures the selected Hyprland output, listens on loopback port 5900, and runs with remote input disabled. WayVNC authentication is off because its authenticated mode requires TLS; the short session code is checked at the WebSocket gateway instead.
- **Websockify** serves the public receiver page and proxies the WebSocket token to WayVNC. A small project wrapper passes the accepted socket's peer IP to a custom token plugin supporting per-session random credentials, fixed custom UTF-8 credentials, and no-password sessions. Five failed attempts trigger a 60-second cooldown for that peer; a valid credential clears the peer's counter. Every authenticated connection atomically acquires one of the configured viewer slot locks (default 1, configurable 1–8); the kernel releases its slot when the WebSocket worker exits.
- When all viewer slots are occupied, the token plugin routes that authenticated attempt to a session-local loopback RFB rejection endpoint. It completes the RFB 3.8 security handshake with a failure reason, allowing noVNC to show a specific “viewer limit reached” message. Invalid credentials remain rejected before any screen data is exposed.
- **noVNC** provides browser-side RFB decoding, viewport scaling, and fullscreen support.
- **Omarchy / Quickshell integration** is a bar widget that invokes `scripts/omarchy-cast` by resolving its path relative to the installed plugin. No executable is registered in `~/.local/bin`, and no post-install CLI setup is required. On load it checks WayVNC, noVNC, Websockify, OpenSSL, and wl-clipboard. The clipboard package only supports the local copy-link and copy-install-command actions; no clipboard data is shared with the receiver. Missing dependencies put the widget in warning color and expose a recommended install command. Clicking the idle icon opens a control card; sharing starts only after the user presses Start. While sharing, the icon turns red and the card shows connection details, copy and stop actions, and a route to a separate settings window. Port, default output, quality, and transport mode are configured in that window. Right-clicking the bar icon opens settings.

## Runtime shape

```text
Browser --HTTPS / WSS by default; HTTP / WebSocket by explicit opt-in--> Websockify on configurable TCP port (default 6080)
                                                   |
                                                   +-- authenticated proxy --> WayVNC 127.0.0.1:5900
```

The base page is intentionally reachable without a code. Screen data is available only through the configured WebSocket authentication mode. In no-password mode, any device that can reach the service may attempt a viewer connection, subject to the configured concurrent viewer limit. HTTPS/WSS is the default. Each session uses a self-signed certificate with the sender's current LAN IP addresses. Browsers show their normal certificate warning. Before revealing the password form, the receiver requires viewers to confirm that they obtained the sender's SHA-256 fingerprint through a separate trusted channel and compared it with the browser's certificate details. The app cannot read browser certificate details; the checkbox records the viewer's manual confirmation. HTTP remains available only after explicit selection in Settings. The sender labels the HTTP start action and shows plaintext warnings before and during the session; credentials and screen pixels are visible to other devices on the LAN. Authentication throttling is per peer IP: five failures trigger a 60-second cooldown for that IP, and a valid password clears its failure state. The full-viewer RFB rejection endpoint has eight bounded workers and a three-second handshake timeout. WayVNC/Websockify logs rotate at 2 MiB with three backups.

The 1K/2K/3K/4K presets are sender-side RFB quality/compression profiles. They do not change the sender's physical output mode or source framebuffer dimensions. The browser does not select quality. While sharing, the sender writes the active preset and diagnostics visibility flag to a local `quality.json`; the receiver polls it and updates noVNC's live `qualityLevel` and `compressionLevel`, which sends updated RFB encoding preferences without reconnecting. The optional browser overlay reports connection state, source framebuffer resolution, active sender preset, and control-channel round-trip time. That timing measures the browser-to-cast-host status request only; it is not end-to-end frame latency. HTTP links place the password in the URL fragment so the initial page request does not transmit it; the receiver submits it only after the viewer presses Connect. HTTPS links do not include the password. The receiver first requires a manual certificate identity confirmation, then reveals the password form. noVNC `scaleViewport` uniformly fits the source framebuffer to the receiver container, centering it without cropping; fullscreen is provided by the browser's native controls.

The plugin ships English and Simplified Chinese catalogs and follows the language selected in Omarchy's Region settings. The app does not configure the firewall. The user must allow TCP access to the configured port. The panel reports active viewers against the session limit. A full session rejects new viewers without displacing connected viewers; a slot is released when its WebSocket connection closes. Limit changes apply to the next session.

Each launched WayVNC and Websockify process inherits an Omarchy Cast marker. Shutdown waits for those processes and the configured TCP listener to disappear before reporting completion, escalating from SIGTERM to SIGKILL when needed. Startup inspects `/proc` listener ownership: a confirmed Omarchy Cast listener can be force-cleaned from the control card and retried, while external or unknown listeners are reported with process details and must be stopped by the user or avoided by changing the port. No external process is killed automatically.

## Development sequence

1. Validate capture and output selection on the dedicated Omarchy VM.
2. Verify direct LAN browser access, code validation, configured concurrent viewer limit, and fullscreen.
3. Keep the service lifecycle and temporary session credentials tied to manual start/stop.
4. Refine the panel and receiver page from acceptance feedback.

Test machine access details are intentionally kept outside the public project documentation.
