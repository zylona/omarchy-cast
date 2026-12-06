# Omarchy Cast

**面向 Omarchy 和 Hyprland 的局域网浏览器投屏工具。** 从 Omarchy 状态栏启动投屏，分享连接链接，接收者即可用现代浏览器观看，无须安装应用、扩展或驱动。

Omarchy Cast 面向可信局域网中的快速、短时分享。服务仅在发送端手动启动后运行，状态栏图标会明确显示共享状态。默认使用 HTTPS；只有发送端在设置中明确选择后才使用 HTTP。

[English](README.md)

## 项目简介

Omarchy Cast 面向会议演示、课堂汇报、论文展示和屏幕讲解。它捕获选定的 Hyprland 显示器，通过局域网传输画面，并使用基于 noVNC 的双语网页作为接收端。

- 通过 Omarchy 状态栏插件启动和停止投屏。
- 局域网直接连接，不依赖云账号、中继、隧道或互联网。
- Windows、Linux 等设备使用浏览器接收，无须安装客户端。
- 默认只读，禁用远程键盘和鼠标输入。
- 支持每次随机密码、固定自定义密码或无密码模式。
- 同时观看人数上限可设为 **1–8**，默认 **1**；达到上限后拒绝新观众，不断开现有观众。
- 发送端提供 **1K、2K、3K、4K、原画** 画质预设。
- 状态栏面板显示连接地址、当前观众数、上限、共享显示器和服务状态。
- 独立设置窗口可管理端口、默认显示器、画质、认证方式和人数上限。
- 接收页面提供英文和简体中文内容。

Omarchy Cast 是屏幕观看工具，不是远程桌面；不提供远程控制、文件传输或剪贴板共享。

## 工作原理

```text
Hyprland 显示器
      │ Wayland 捕获
      ▼
   WayVNC ── RFB，默认监听 127.0.0.1:5900；若端口被占用则自动选择其他本地端口
      ▲
      │ 认证后的代理连接
 Websockify ── 默认 HTTPS + WSS；明确选择后使用 HTTP + WebSocket
      │
      ├── 接收网页和 noVNC 客户端
      └── 浏览器观众（不超过人数上限）
```

WayVNC 负责捕获和编码屏幕。Websockify 提供接收网页，并将浏览器的 WebSocket 流量代理到 WayVNC。noVNC 在浏览器中解码并显示 RFB 画面。插件直接调用自身目录中的会话管理程序，负责依赖检测、设置、凭据和投屏生命周期。

接收者可以在认证前打开基础页面，但必须通过会话认证才能建立画面连接。每个认证通过的观众会原子占用一个服务端名额，断开后自动释放。人数已满时，新连接会收到明确的“观看人数已满”提示。

## 实现与验收状态

MVP 已完成，并已安装到 Omarchy/Hyprland 测试虚拟机。局域网浏览器观看、认证、只读捕获、全屏、设置和人工画面验收均已进行。两个本地浏览器同时观看也已通过 VM 人工验收；更高并发数量及慢速客户端对其他观众的影响尚未测定。

人数上限默认是 1。提高上限会增加发送端负载和出站网络流量，实际承载能力取决于画面变化、画质、发送端硬件和网络状况。1–8 是可配置上限，不代表性能保证。

更多实现与验证细节见[验收记录](docs/acceptance.md)、[架构说明](docs/architecture.md)和[MVP 需求基线](docs/requirements.md)。

## 系统要求

### 发送端

- 运行 Hyprland 的 Omarchy，使用受支持的 wlroots Wayland 合成器会话。
- 启动投屏时存在可用的 Wayland 和 Hyprland 会话环境。
- 安装 Python 3、`wayvnc`、`novnc`、`websockify`、`openssl` 和 `wl-clipboard`。
- 如果使用其他设备观看，发送端不需要安装浏览器；用本机浏览器验收时需要现代浏览器。

### 接收端

- 当前版本的 Chrome、Chromium、Microsoft Edge 等浏览器。
- 能访问发送端 IP 地址和所配置的 TCP 端口。
- 不需要安装应用、扩展、插件，也不需要管理员权限。

根据系统配置来源，Arch 上的 `novnc` 和 `websockify` 可能需要通过 AUR 安装。插件会检测所需组件，缺少依赖时显示推荐安装命令。

## 安装

从插件市场安装并启用插件：

```sh
omarchy plugin add https://github.com/zylona/omarchy-cast.git --enable
```

插件会检测发送端依赖；缺少依赖时会显示可复制的安装命令。插件直接运行自身目录中的 CLI，不需要额外注册命令、修改 `PATH` 或运行安装脚本。也可以使用 `yay` 手动安装依赖：

```sh
yay -S --needed wayvnc novnc websockify openssl wl-clipboard
```

从本地源码目录开发或试用时，可将 checkout 链接到插件目录：

```sh
git clone https://github.com/zylona/omarchy-cast.git
cd omarchy-cast
./scripts/install.sh
```

该脚本会将 checkout 链接到 `~/.config/omarchy/plugins/io.github.zylona.omarchy-cast` 并启用插件；不会安装系统依赖，也不会在 `~/.local/bin` 创建命令。

## 卸载

本地 checkout 安装可运行以下命令停止投屏并移除插件链接：

```sh
./scripts/uninstall.sh
```

市场安装的插件可使用以下命令移除：

```sh
omarchy plugin remove io.github.zylona.omarchy-cast
```

卸载会保留用户设置和日志。如需同时删除，可自行删除 `~/.config/omarchy-cast` 和 `~/.local/state/omarchy-cast`。

## 使用方法

1. 点击 Omarchy 状态栏上的 **Cast** 图标。
2. 默认选择 HTTPS。卡片显示加密提示和**通过 HTTPS 开始**按钮。若要使用明文 HTTP，先在设置中明确选择 HTTP；卡片随后显示风险提示和**通过 HTTP 开始**按钮。只有点击对应按钮后才会启动投屏。
3. 将卡片显示的局域网链接发给观众。
4. 观众在浏览器中打开链接。HTTPS 使用会话自签名证书，浏览器会显示证书警告。接收页会先隐藏密码表单；观众必须通过单独的可信渠道取得发送端 SHA-256 指纹，与浏览器证书详情比对并勾选确认后，才能输入密码。HTTP 模式只有在发送端设置中明确选择后才可用，链接可预填密码。全屏使用浏览器自带控件；接收端不能控制发送端。
5. 面板显示当前观众数和人数上限。会议结束后点击 **停止投屏**，本次会话凭据随之失效。

右键点击状态栏图标，或在卡片中打开 **设置**，可配置持久化默认值。服务端口默认为 **6080**。修改端口后在下次启动时生效；当前会话继续使用启动时的设置。

### 认证方式

- **随机密码：** 每次启动生成新的 6 位密码。
- **自定义密码：** 跨会话保存的固定密码，不限制字符种类和长度，但不能为空。设置窗口会直接显示输入内容。
- **无密码：** 能访问服务地址的设备均可尝试连接，但仍受同时观看人数上限限制。

基础接收页面可在局域网访问；屏幕画面连接受所选认证方式和人数上限保护。使用结束后请停止投屏服务。

### 画质预设

预设调整发送端的 RFB 画质和压缩偏好，**不会**改变物理显示器分辨率，也不保证特定像素尺寸。**原画**表示以源 framebuffer 分辨率请求最高画质。浏览器会等比缩放并居中显示画面，不裁切内容。投屏期间可在发送端切换画质，已连接的浏览器无需重连即可应用变化。

### 网络与防火墙

服务在配置的 TCP 端口监听，默认 **6080**。如果防火墙阻止接收端访问，请在发送端放行该 TCP 端口。Omarchy Cast 只提示需要开放的端口，不会创建、删除或修改防火墙规则。请使用插件展示的局域网地址；项目不使用隧道或中继。

## 安全与隐私

- WayVNC 仅监听本机回环地址，并禁用远程输入。
- Omarchy Cast 面向可信局域网内的短时演示。默认 HTTPS 会加密传输密码和屏幕画面。每次会话使用自签名证书，因此浏览器会显示标准证书警告。
- 旧版默认 HTTP 时保存的 HTTP 值会在升级后按 HTTPS 处理；如仍需 HTTP，请在设置中重新明确选择。
- HTTPS 接收页会先隐藏密码表单。观众必须通过单独的可信渠道取得发送端 SHA-256 指纹，与浏览器显示的证书详情比对并勾选确认后，才能输入密码。应用无法直接读取浏览器证书详情；勾选框记录的是观众手动核验结果。若指纹不一致或无法核验，请勿继续。
- HTTP 不加密，仅在发送端于设置中明确选择后才可用。发送端会标明 HTTP 启动按钮，并在启动前和共享期间显示风险提示。同一网络中的其他设备可能监听密码和屏幕画面。
- HTTP 链接可将密码放在 URL 片段中以便自动填入。片段不会随初始网页请求发送；接收端仅在观众点击连接后提交密码，但后续 WebSocket 认证和屏幕画面仍未加密。
- 现场会议中，观众可以通过查看发送端显示器辨认正在展示的内容，但这不能验证网络连接或证书身份；HTTPS 下仍须完成指纹核验。
- 自定义密码保存在当前用户的 Omarchy Cast 配置文件中，文件权限仅允许用户访问。会议等短期场景可使用随机密码。
- 无密码模式允许任何可访问服务的设备尝试观看，并发人数仍受上限控制。
- 应用不会设置防火墙规则、创建隧道或连接云端服务。

## 配置与诊断

持久化配置保存在：

```text
~/.config/omarchy-cast/config.json
```

持久会话元数据和日志保存在 `~/.local/state/omarchy-cast/`。短期凭据、TLS 证书和接收网页暂存目录（包括 noVNC 链接及实时画质状态）保存在 `$XDG_RUNTIME_DIR/omarchy-cast/`，停止服务时会清理。投屏期间不会改写插件安装目录。常用命令：

```sh
~/.config/omarchy/plugins/io.github.zylona.omarchy-cast/scripts/omarchy-cast status
~/.config/omarchy/plugins/io.github.zylona.omarchy-cast/scripts/omarchy-cast config
~/.config/omarchy/plugins/io.github.zylona.omarchy-cast/scripts/omarchy-cast doctor
~/.config/omarchy/plugins/io.github.zylona.omarchy-cast/scripts/omarchy-cast stop
```

建议通过设置窗口修改端口、默认显示器、画质、认证方式、自定义密码、观众人数上限和 HTTPS/HTTP 传输方式。`doctor` 命令会报告缺失依赖。日志位于 `~/.local/state/omarchy-cast/logs/`；WayVNC 和 Websockify 日志达到 2 MiB 后轮转，最多保留三个备份。

## 开发结构

```text
manifest.json             Omarchy 插件清单（位于仓库根目录）
BarWidget.qml             Omarchy / Quickshell 状态栏组件
Settings.qml              设置窗口
i18n/                     英文和简体中文界面文案
scripts/omarchy-cast      会话生命周期与配置 CLI
scripts/cast_auth.py      Websockify 认证与观众名额管理
scripts/reject_viewer.py  满员时返回 RFB 提示
web/                      浏览器接收页面
docs/                     需求、架构和验收记录
```

屏幕捕获和 RFB 传输由 WayVNC 负责，浏览器 RFB 客户端复用 noVNC。项目自己的代码主要处理 Omarchy 界面、会话生命周期、认证、观众上限和接收页面体验。

## 许可证

Omarchy Cast 使用 [MIT 许可证](LICENSE)发布。
