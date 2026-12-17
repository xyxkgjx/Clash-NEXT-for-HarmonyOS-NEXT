<div align="center">

<img src="entry/src/main/resources/base/media/startIcon.png" alt="Clash NEXT Icon" width="108" height="108" />

# Clash NEXT for HarmonyOS NEXT

**基于现代化设计语言的纯血鸿蒙（HarmonyOS NEXT）原生 Mihomo / Clash Meta 代理客户端**

[![Platform](https://img.shields.io/badge/HarmonyOS%20NEXT-5.0%2B%20(API%2012%2B)-0A59F7?style=flat-square)](https://developer.huawei.com/)
[![Core](https://img.shields.io/badge/Mihomo-v1.19.35-10B981?style=flat-square)](https://github.com/MetaCubeX/mihomo)
[![Release](https://img.shields.io/badge/Release-v1.0.2-2563EB?style=flat-square)](https://github.com/xyxkgjx/Clash-NEXT-for-HarmonyOS-NEXT/releases/tag/v1.0.2)
[![License](https://img.shields.io/badge/License-GPL--3.0-orange?style=flat-square)](LICENSE)

</div>

---

## 简介

**Clash NEXT** 是专为纯血鸿蒙（HarmonyOS NEXT / OpenHarmony Stage 模型）打造的原生代理客户端，基于 `ArkTS` + `ArkUI` + `Node-API (C++)` 构建，内嵌 **`mihomo v1.19.35`** 核心与原生 `VpnExtensionAbility` 系统隧道，适配直板手机、折叠屏、平板以及 **HarmonyOS PC（`2in1`）** 设备。

> 当前版本为 [v1.0.2](https://github.com/xyxkgjx/Clash-NEXT-for-HarmonyOS-NEXT/releases/tag/v1.0.2)，提供 `arm64-v8a` 和 `x86_64` 双架构安装包。

---

## 界面设计

- 在「设置 → 通用 → 应用外观」中可分别开关渐变背景和通透质感。透明度范围为 0%～100%，默认 40%，可一键恢复。
- 侧栏、底部导航和仪表盘代理模式支持跟手滑动，松手后吸附到最近的选项。页面切换和上下文菜单带有过渡动画。

- **多端自适应与自由多窗适配**：
  - **宽屏 / 平板 / 鸿蒙 PC（`2in1`）**：支持可折叠左侧导航栏（图文模式 / 纯图标模式切换），极扁自由多窗下侧边栏与所有弹窗/空状态均支持独立滚动、顶部对齐与按钮防裁切；仪表盘、代理节点与订阅卡片高度统一对齐。
  - **竖屏 / 手机**：底部五栏原生导航 + 顶部快捷启停状态胶囊，开关状态与实时网速联动同步。
- **全场景按压与鼠标悬停反馈**：全局导航栏、选项卡、策略组胶囊、节点卡片、设置项开关与弹窗按钮均支持触摸按压反馈（带 10vp 滑动防误触）及鸿蒙 PC / 鼠标接入时的 `.onHover` 上下文高亮反馈。
- **深浅主题与视觉细节**：支持跟随系统 / 浅色 / 深色主题切换、多档全局字体缩放，配备定制毛玻璃猫咪图标与线性/填充态矢量导航图标。

---

## 核心功能

### 1. 仪表盘（Dashboard）
- 可查看本次、今日和累计上下行流量，以及实时速率、活动连接数、内核内存与运行时长。
- 顶部 Hero 卡片一键启停 VPN 代理，支持 **规则（Rule）/ 全局（Global）/ 直连（Direct）** 模式实时切换。
- 统一高度卡片展示当前主策略组节点、激活订阅用量与到期时间，提供测试延迟、更新订阅、查看日志、网络设置快捷入口。

### 2. 网络与分应用代理（Network & Access Control）
- 基于鸿蒙 `VpnExtensionAbility` 接管系统流量，支持 `Mips` / `gVisor` / `Mixed` / `System` 栈切换、绕过私有网络、DNS 劫持、IPv6 与系统代理开关。
- 内置 80+ 常见纯血鸿蒙应用图标目录（含 **卓易通**、**出境易** 容器标识），自动探测已安装应用，支持按分类筛选、关键词搜索与自定义包名持久化管理。

### 3. Meta 内核特性与覆写（Meta & Override）
- 支持端口（HTTP / Socks / Mixed / Redirect / TProxy / Controller）、认证、Allow LAN、IPv6、日志级别、Hosts、DNS / Fake-IP 等配置覆写与一键重置。
- 支持 Unified Delay、Geodata 模式、TCP 并发、Find Process Mode 及 Sniffer 域名嗅探配置，内置 `geoip.metadb`、`geosite.dat` 与 `ASN.mmdb`（支持自定义导入）。

### 4. 实时日志、连接管理、通知保活与版本更新（Logs, Connections & Updates）
- **实时日志与连接管理**：支持日志级别筛选、搜索、暂停/恢复（状态重启记忆）、复制清空，以及活动连接详情查看与断开。
- 「设置 → 通用」可开关流量通知，关闭后会撤销应用的流量通知。「连接与共享」可设置异常自动恢复。
- **精确失败诊断与内置版本检查**：启动失败按实际系统原因分别提示（如 VPN 冲突、应用联网权限受限、无网络或授权拒绝等）；支持后台静默检查更新（侧栏/设置红点提示，不打断操作），点击客户端版本弹出可独立滑动的 Markdown 原生排版更新说明。

---

## 安装说明

> 由于网络代理工具无法上架华为鸿蒙应用市场，纯血鸿蒙对外部 `.hap` 要求绑定目标设备 UDID 签名后方可通过 `hdc` 安装，因此 Releases 仅提供 **纯净未签名安装包 `Clash-NEXT-v1.0.2-unsigned.hap`**。可任选以下 4 种方式安装：

### 方式一：使用开源软件一键签名安装（推荐普通用户）
适合不安装 DevEco Studio 的用户，通过开源鸿蒙侧载签名工具完成一键签名与安装：
1. 从 [Releases v1.0.2](https://github.com/xyxkgjx/Clash-NEXT-for-HarmonyOS-NEXT/releases/tag/v1.0.2) 下载 `Clash-NEXT-v1.0.2-unsigned.hap`；
2. 设备开启 **开发者模式** 与 **USB 调试 / 无线调试**，连接到电脑；
3. 下载社区开源一键签名安装工具（如 GitHub 搜索支持 HarmonyOS NEXT 的开源 **Install-HAP / 鸿蒙自签名安装器** 或 `hap-sign-tool` 图形封装工具），在工具内登录华为开发者账号并选择本地 `.hap`，即可自动完成 UDID 绑定、申请证书签名并一键 `hdc install` 到设备。

### 方式二：让 AI 编程助手一键自动安装（推荐开发者/高效率）
如果你正在使用具备终端操作能力的 AI 助手（如 **Antigravity、Cursor、Claude Code、Cline、Windsurf** 等）：
1. 电脑安装好 **DevEco Studio**（确保自带 `hdc` 工具链，或至少一次通过 DevEco 登录账号生成过本机调试签名）；
2. 设备开启 **无线调试**（记下 `<设备IP>:<端口>`）或插入 USB，在项目中用 AI 打开本仓库目录并发送指令即可一键完成编译、签名与安装：
   ```text
   请使用当前电脑上的 DevEco Studio SDK、hvigorw 和 hdc 工具链，连接我的鸿蒙设备 192.168.x.x:xxxxx，编译 ClashMeta（Clash NEXT）的 signed HAP 并执行 hdc install -r 安装到设备上，最后拉起应用验证。
   ```

### 方式三：手动下载未签名 HAP 自签名并用 hdc 安装
1. 前往 [Releases v1.0.2](https://github.com/xyxkgjx/Clash-NEXT-for-HarmonyOS-NEXT/releases/tag/v1.0.2) 下载 `Clash-NEXT-v1.0.2-unsigned.hap` 及校验文件 `SHA256SUMS.txt`；
2. 使用华为开发者账号在 [AppGallery Connect](https://developer.huawei.com/) 或 DevEco Studio 中为目标设备 UDID 签发调试证书与 Profile（`.p12` / `.cer` / `.p7b`），利用 `hap-sign-tool` 对 `.hap` 完成签名得到 `Clash-NEXT-v1.0.2-signed.hap`；
3. 连接设备（USB 或无线 `hdc tconn <设备IP>:<端口>`）后运行安装：
   ```bash
   hdc install -r Clash-NEXT-v1.0.2-signed.hap
   ```

### 方式四：从源码通过 DevEco Studio 编译运行
1. 克隆仓库并拉取对应版本的 `mihomo` 核心源码（重新编译 `.a` 静态库时需要 Go 1.24+）：
   ```bash
   git clone https://github.com/xyxkgjx/Clash-NEXT-for-HarmonyOS-NEXT.git
   cd Clash-NEXT-for-HarmonyOS-NEXT
   git clone --depth=1 --branch v1.19.35 https://github.com/MetaCubeX/mihomo.git core/mihomo
   ```
   首次从源码构建时，在 PowerShell 设置 `DEVECO_SDK_HOME` 后运行 `.\core\scripts\build-core-ohos.ps1 -Arch all`，生成双架构静态库。
2. 使用 DevEco Studio 打开根目录，在 `File → Project Structure → Signing Configs` 登录华为账号并勾选 `Automatically generate signature`，点击右上角 **Run (`entry`)** 自动签名并部署到设备。

---

## 使用说明

1. **首次开启 VPN 授权**：点击「启动代理」时请在系统弹窗点击允许；开启前请关闭设备上的其他 VPN/代理应用，或确保允许 Clash NEXT 的系统联网权限（否则 UI 无法连接本地内核）。
2. **导入订阅配置**：支持订阅 URL 导入、系统安全剪贴板 **「粘贴」** 一键导入、浏览器 `clash://install-config?...` 深度链接一键导入，也可以手动新建，或先选择本地 YAML 文件再确认导入。运行中切换配置会显示进度，无需重启代理。
3. **卓易通 / 出境易分流**：在「设置 → 网络与 VPN → 分应用包名列表」中直接勾选「卓易通」或「出境易」，即可让容器内运行的安卓应用统一走代理或绕过。
4. **检查更新**：启用「设置 → 帮助与文档 → 自动检查更新」后，启动发现新版本仅在设置栏显示红点提示；点击「客户端版本」可弹出完整更新日志与 GitHub 下载入口。
5. **局域网共享**　仅在可信网络下开启「设置 → 连接与共享 → 局域网共享」。启动代理后，在接入设备的 Wi-Fi 设置中选择手动代理，按接入设备的 IPv4 地址匹配共享页中的网段，填写对应的主机名和端口。
6. **意见反馈**　在「设置 → 关于 → 意见反馈」点击复制邮箱。

---

## 开源致谢与免责声明

- **核心驱动**：感谢 [MetaCubeX/mihomo](https://github.com/MetaCubeX/mihomo) 提供开源代理核心（GPL-3.0）。
- **规则与特性参考**：感谢 [ClashMetaForAndroid](https://github.com/MetaCubeX/ClashMetaForAndroid) 对 Geo 数据库结构与核心特性的开源参考贡献。
- **许可与免责**：本项目遵循 [GPL-3.0](LICENSE) 开源协议发布，**仅用于网络技术学习、科研实验与合规开发调试**。开发者不提供任何代理节点或网络加速服务，请严格遵守所在国家及地区的法律法规使用本软件。
