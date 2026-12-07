# MVP acceptance log

**Date:** 2026-12-05
**Sender:** Dedicated Omarchy / Hyprland test VM
**Receiver:** Chromium on the development Omarchy host, direct LAN path (no SSH tunnel)

## Implemented and checked

- Omarchy bar widget and session CLI installed on the VM. The widget passes the Omarchy manifest validator and is placed on the right side of the bar.
- Session start selected `Virtual-1`; WayVNC ran with `--disable-input`, bound to `127.0.0.1:5900`; Websockify served the receiver on TCP 6080.
- The service generated a six digit session code and reported a direct sender LAN URL on TCP 6080.
- The VM firewall initially blocked direct access. At the user's instruction, TCP 6080 was opened on the test VM. The app itself does not change firewall rules.
- From the development host, direct HTTP (no tunnel) returned 200 and the page title was `Omarchy Cast`.
- Direct WebSocket authentication rejected a wrong code before VNC data. A valid code returned the RFB 3.8 banner and VNC security type None. A concurrent second viewer was rejected; reconnect after the first viewer disconnected succeeded.
- Chromium headless opened the direct LAN URL and the noVNC client reported `已连接 · 只读`.
- The connected framebuffer reports 1280x800. The browser's shared area remained black because the VM was locked; see below.
- Port default is 6080 and is persistently configurable through `omarchy-cast set-port`; changing it to 6081 and back survived status reads. The bar widget exposes the port setting while stopped.
- Stop removed the session token and listeners. Restart generated a different code; the old code was rejected and the new code was accepted.

## Blocked visual check

At the time of this acceptance, the VM desktop was at its Omarchy lock screen. Chromium connected and reported a 1280x800 framebuffer, but the shared canvas remained black while WayVNC logged that capture was paused because the output was off. This does not verify rendered screen pixels for the current MVP session. The earlier prototype was visually confirmed by the user, but the updated custom receiver still needs a visual check with the VM unlocked.

The user unlocked the VM and completed the manual visual check in the browser; the current MVP receiver displayed the screen correctly. Full visual acceptance passed. The test session was stopped afterward, its token and listeners were cleared, and the manually configured UFW TCP 6080 rule was left in place.

## Sender-side live quality update

The implementation removes the quality preset from receiver URLs. During an active session, the bar card exposes 1K/2K/3K/4K/Original chips; the receiver polls the local quality state and updates noVNC RFB encoding preferences without reconnecting. The user confirmed that sender-side quality changes are visible in the receiver.

## Status bar interaction update

The current UI provides dependency checks, a compact bar control card, and a separate settings window. Missing dependencies put the icon in warning color and expose an installer action that opens an Omarchy floating terminal, plus a copy action. With yay/paru it uses the package helper; without one it installs repository prerequisites and builds the pinned AUR recipes for noVNC and Websockify. The idle card has an explicit Start action; while active, the icon turns red and the card shows links, viewer count/limit, quality controls, copy, stop, and settings actions. Right-click opens settings. The settings window contains dependency status, port, default output, quality, authentication mode and custom password, and the maximum simultaneous viewer count. Plugin updates have been deployed to the test VM.

## Multiple viewers and full-limit feedback

The sender supports a configurable concurrent viewer limit from 1 to 8, defaulting to 1. Local protocol checks verified atomic slot allocation, slot release, arbitrary custom-password characters, and the RFB reason used to tell a full viewer that the limit has been reached. At the time this note was first recorded, multi-browser concurrent viewing had not yet been accepted end-to-end on the VM.

The user subsequently confirmed that two local browser viewers passed manual acceptance against the service running on the Omarchy VM. This confirms the configured two-viewer session path; broader capacity and slow-client behavior are not yet characterized.

## Marketplace security review remediation

**Date:** 2026-12-06

The security review requested encryption, peer-scoped authentication throttling, bounded full-viewer rejection handling, and bounded logs. The owner clarified that the product is for fast, short-lived sharing on a trusted LAN, so HTTP remains the default; optional HTTPS is provided with sender fingerprint verification. HTTP use is made explicit by the sender's per-session “start over HTTP” action and concise warnings on the sender. The marketplace maintainer may still require default encryption for listing.

- HTTP is the default transport. The sender warns before starting each HTTP session and while it is active. Passwords in HTTP links are stored in the URL fragment, which browsers do not send in the initial page request. The receiver submits the password only after the viewer presses Connect; the WebSocket credential and pixels remain plaintext on the LAN.
- Optional HTTPS/WSS generates a 30-day self-signed certificate with the sender's active LAN IP addresses in its subject alternative names; the private key is mode `0600` in the runtime directory and both files are removed when the session stops. The sender shows the certificate SHA-256 fingerprint, which users can share through a trusted channel for manual comparison. The HTTPS link does not include the password. Browsers display their normal certificate warning because the LAN service has no public CA.
- Authentication failures are stored under a SHA-256 key derived from the accepted socket peer IP, shared safely across Websockify worker processes with `flock`, capped at 256 peer records, and expired after ten minutes. Five failures block only that IP for 60 seconds; a valid credential clears its counter.
- The full-viewer rejection endpoint accepts at most eight concurrent handshakes, uses a three-second socket timeout, and immediately closes connections above its worker cap.
- WayVNC and Websockify output is streamed through a bounded log runner. Each active log is capped at 2 MiB with three rotated backups (8 MiB total maximum per service log). The rejection helper writes no persistent log.
- Local checks passed on the previous TLS-default implementation: Python compilation and JSON parsing; isolated peer-throttle behavior; IPv4/IPv6 certificate SAN and key permissions; Websockify 0.13.0 wrapper import and TLS CLI options; peer-IP propagation; HTTPS page request and plaintext rejection; log rotation; bounded rejection endpoint timeout; Omarchy manifest validation and bar rendering.
- At the time this note was first written, acceptance for the revised transport flow had not been repeated; see the completed VM retest below. This HTTP-default retest records the prior behavior and is superseded by the marketplace follow-up below.

## HTTP-default sender notices and VM retest

**Date:** 2026-12-06

- The sender card uses compact, single-line HTTP notices before start and during sharing so the warnings do not add a large text block to the popup. The HTTP start button explicitly names the transport.
- The receiver page keeps its existing bilingual password form. It does not show an added HTTP risk notice or an in-page certificate verification card. In HTTP mode, the session password is prefilled from the URL fragment; the initial request contains only `/`.
- Deployed the final working tree to the Omarchy VM and passed `omarchy plugin validate`; reloaded the plugin. The dependency check reported WayVNC, noVNC, Websockify, and wl-copy available.
- Default HTTP start selected `Virtual-1` and returned a direct HTTP link with the session password in its URL fragment and `tlsEnabled=false`. The browser received HTTP 200. Chromium showed the password prefilled and the unchanged compact receiver page, then connected successfully as read-only at 1280×800; VM viewer count became 1.
- Optional HTTPS start returned a direct HTTPS link without a password, generated a session certificate and sender fingerprint, and served the receiver page over TLS (checked with `curl -k`, HTTP 200). The receiver stays on the same password form; the browser's normal self-signed certificate warning remains.
- Stopped both sessions. TCP 5900 and 6080 listeners, the session token, and the temporary TLS certificate were removed. Restored the VM's persistent setting to HTTP (`tls_enabled=false`) and left the service stopped.
- The VM's WayVNC log reported that capture was paused because its output was off. The protocol connection and framebuffer dimensions passed, but this run did not independently verify visible desktop pixels. The user had previously passed manual visual acceptance on this VM.

## Marketplace follow-up: HTTPS default and required receiver confirmation

The marketplace reviewer requested encrypted transport by default and a receiver-side certificate identity check before password entry or stream start. The implementation now defaults new configurations to HTTPS and migrates an unconfirmed legacy HTTP default to HTTPS. HTTP remains available only after explicit selection in Settings and continues to show sender-side warnings. For HTTPS, the receiver hides the password form until the viewer confirms they obtained the sender fingerprint through a separate trusted channel and compared it with browser certificate details. The browser certificate itself is not exposed to page JavaScript; this is a manual confirmation gate, not an automatic certificate comparison.

VM acceptance for this follow-up:

- Confirmed a fresh configuration and a legacy unconfirmed `tls_enabled=false` configuration both resolve to HTTPS. A saved `transport_user_selected=true` HTTP preference remains HTTP.
- Deployed the update to the Omarchy VM, validated the plugin manifest, and reloaded the plugin. The VM's existing HTTPS setting was retained.
- Started HTTPS on the VM. The receiver opened the HTTPS URL without a password in it. Chromium showed the certificate gate with the password form hidden. Submitting before confirmation left the stream disconnected; after checking the confirmation, the password form appeared and the viewer connected read-only at 1280×800.
- Explicitly selected HTTP in the VM configuration and started a session. The receiver showed no certificate gate, prefilled the password from the URL fragment, and connected read-only at 1280×800.
- Stopped both sessions, verified the HTTPS key/certificate and listener ports were cleared, restored the VM's HTTPS preference, and left sharing stopped. Chromium automated the confirmation checkbox; the viewer's comparison of browser certificate details with the separately conveyed fingerprint remains a human action by design.

## Marketplace install flow and active sharing preview

- Changed both QML entry points to resolve `scripts/omarchy-cast` relative to the installed plugin folder. Bar and Settings actions no longer depend on a `~/.local/bin/omarchy-cast` link.
- Removed the separate local-checkout setup path. Installation and removal now use the Omarchy plugin manager; sender dependencies remain separately detected and documented.
- Confirmed `omarchy plugin validate .` passes and `omarchy agent look plugin .` renders the bar widget without QML errors. Python compilation, shell syntax, manifest JSON parsing, and `git diff --check` pass.
- Captured the updated English marketplace preview from the live Omarchy Quickshell popup using a temporary local demo status provider. The address uses the documentation-only `192.0.2.0/24` range and the displayed code/fingerprint are synthetic. Removed the temporary plugin from the local bar after capture.
- The marketplace entry still needs its `Manual setup` catalog status refreshed by a maintainer. The plugin now launches without a separately registered CLI; sender packages remain a separate prerequisite surfaced by the dependency check.
