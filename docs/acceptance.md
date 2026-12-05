# MVP acceptance log

**Date:** 2026-12-05
**Sender:** Dedicated Omarchy / Hyprland test VM
**Receiver:** Chromium on the development Omarchy host, direct LAN path (no SSH tunnel)

## Implemented and checked

- Omarchy bar widget and session CLI installed on the VM. The widget passes the Omarchy manifest validator and is placed on the right side of the bar.
- Session start selected `Virtual-1`; WayVNC ran with `--disable-input`, bound to `127.0.0.1:5900`; Websockify served the receiver on TCP 6080.
- The service generated a six digit session code and reported a direct sender LAN URL on TCP 6080.
- UFW initially blocked direct access. At the user's instruction, TCP 6080 was opened with `sudo ufw allow 6080/tcp` on the test VM. The app itself does not change firewall rules.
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

The current UI provides dependency checks, a compact bar control card, and a separate settings window. Missing dependencies put the icon in warning color and expose the recommended install command. The idle card has an explicit Start action; while active, the icon turns red and the card shows links, viewer count/limit, quality controls, copy, stop, and settings actions. Right-click opens settings. The settings window contains dependency status, port, default output, quality, authentication mode and custom password, and the maximum simultaneous viewer count. Plugin updates have been deployed to the test VM.

## Multiple viewers and full-limit feedback

The sender supports a configurable concurrent viewer limit from 1 to 8, defaulting to 1. Local protocol checks verified atomic slot allocation, slot release, arbitrary custom-password characters, and the RFB reason used to tell a full viewer that the limit has been reached. At the time this note was first recorded, multi-browser concurrent viewing had not yet been accepted end-to-end on the VM.

The user subsequently confirmed that two local browser viewers passed manual acceptance against the service running on the Omarchy VM. This confirms the configured two-viewer session path; broader capacity and slow-client behavior are not yet characterized.
