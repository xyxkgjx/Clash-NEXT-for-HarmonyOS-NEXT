<div align="center">

<img src="entry/src/main/resources/base/media/startIcon.png" alt="Clash Via Icon" width="108" height="108" />

# Clash Via for HarmonyOS NEXT

**面向纯血鸿蒙（HarmonyOS NEXT）的原生代理客户端**

[![Platform](https://img.shields.io/badge/HarmonyOS%20NEXT-5.0%2B%20(API%2012%2B)-0A59F7?style=flat-square)](https://developer.huawei.com/)
[![Core](https://img.shields.io/badge/Core-Mihomo-10B981?style=flat-square)](https://github.com/MetaCubeX/mihomo)
[![Release](https://img.shields.io/badge/Release-v1.1.1-2563EB?style=flat-square)](https://github.com/xyxkgjx/Clash-NEXT-for-HarmonyOS-NEXT/releases)
[![License](https://img.shields.io/badge/License-GPL--3.0-orange?style=flat-square)](LICENSE)

</div>

---

## 简介

**Clash Via** 是专为 HarmonyOS NEXT 开发的原生代理客户端，内置 Mihomo 内核。应用采用 ArkTS 与 ArkUI 构建，通过 C++ Node-API 连接内核，使用鸿蒙原生 `VpnExtensionAbility` 建立系统 VPN 隧道，适配手机、折叠屏、平板及鸿蒙电脑（`2in1`）。

> **版本说明**　自 v1.1.0 起，Clash NEXT 正式更名为 Clash Via。

---

## 界面设计

<table>
  <tr><th width="25%">手机</th><th width="75%">平板 / PC / 2in1</th></tr>
  <tr>
    <td align="center"><a href="docs/screenshots/phone.png"><img src="docs/screenshots/phone.png" alt="Clash Via 手机竖屏仪表盘" width="100%"></a></td>
    <td align="center"><a href="docs/screenshots/desktop.png"><img src="docs/screenshots/desktop.png" alt="Clash Via 平板、PC 和 2in1 横屏仪表盘" width="100%"></a></td>
  </tr>
</table>

### 随窗口宽度切换布局

| 使用场景 | 导航与布局 |
| :--- | :--- |
| 手机竖屏、窄窗口 | 底部导航切换仪表盘、代理、配置、日志和设置。顶部显示实时网速，并提供代理开关。 |
| 折叠屏展开、平板横屏、鸿蒙电脑 | 左侧导航栏可折叠，底部常驻代理状态和实时网速。右侧内容区可并排显示多张卡片。 |
| 分屏与自由窗口 | 调整窗口大小时，卡片随可用宽度重新排列。弹窗内容可独立滚动。 |

---

## 核心功能

### 1. 仪表盘（Dashboard）

- **代理控制**　在顶部卡片启停代理，切换规则、全局和直连模式，查看当前配置与运行时长。
- **流量统计**　查看实时速率曲线、本次连接、今日及累计上传与下载量，同时了解活动连接数和内核内存占用。
- **策略与订阅**　查看当前策略组、所选节点、订阅余量及到期时间，可直接更新订阅、查看日志或进入网络设置。

### 2. 配置与数据管理（Profiles & Data）

- **配置管理**　通过订阅地址、剪贴板或本地 YAML 文件导入配置，也可以手动编写。支持编辑、复制、语法校验及批量更新，运行中切换配置无需手动重启代理。
- **备份与恢复**　使用自设密码将配置和应用设置导出为加密文件。换机或重装后，使用备份密码恢复数据。

### 3. 网络与分应用代理（Network & Access Control）

- **分应用代理**　可指定仅让选中的应用使用代理，或让它们绕过代理。支持按类别筛选、搜索应用及手动添加包名，适用于卓易通、出境易等容器应用。
- **连接与共享**　网络切换或连接异常中断后，可自动尝试恢复代理。开启局域网共享后，同一网络或热点下的其他设备可通过手动设置代理接入。

### 4. 配置覆写与内核特性（Overrides & Core Features）

- **配置覆写**　可单独调整代理端口、认证信息、绑定地址和日志级别，保留原始订阅文件。
- **内核特性**　可调整统一延迟、TCP 并发连接和进程查找模式。配置覆写和内核特性可分别重置。
- **Geo 数据库**　内置 GeoIP、GeoSite 和 ASN 数据库，可从本地导入替换。

### 5. 桌面卡片与通知（Widgets & Notifications）

- **桌面卡片**　提供 1×2 和 2×2 两种桌面卡片。两种尺寸均可查看连接状态、启停代理，大卡片还会显示当前配置名称。
- **快捷操作**　长按桌面应用图标可开启或关闭代理。流量通知提供「断开代理」按钮。关闭流量通知后，应用会撤销该通知。

### 6. 日志与连接管理（Logs & Connections）

- 可按级别筛选日志、搜索关键词、暂停或恢复刷新，也可复制和清空日志。暂停状态在重启后保留。
- 可查看活动连接详情，单独断开指定连接。代理启动失败时，应用会提示 VPN 冲突、网络不可用或授权被拒绝等原因。

---

## 安装说明

> 由于网络代理工具无法上架华为鸿蒙应用市场，纯血鸿蒙对外部 `.hap` 要求绑定目标设备 UDID 签名后方可通过 `hdc` 安装，因此 Releases 仅提供 **纯净未签名安装包 `Clash-Via-v1.1.1-unsigned.hap`**。可任选以下 4 种方式安装：

### 方式一：使用开源软件一键签名安装（推荐普通用户）
适合不安装 DevEco Studio 的用户，通过开源鸿蒙侧载签名工具完成一键签名与安装：
1. 从 [Releases v1.1.1](https://github.com/xyxkgjx/Clash-NEXT-for-HarmonyOS-NEXT/releases/tag/v1.1.1) 下载 `Clash-Via-v1.1.1-unsigned.hap`；
2. 设备开启 **开发者模式** 与 **USB 调试 / 无线调试**，连接到电脑；
3. 下载社区开源一键签名安装工具（如 GitHub 搜索支持 HarmonyOS NEXT 的开源 **Install-HAP / 鸿蒙自签名安装器** 或 `hap-sign-tool` 图形封装工具），在工具内登录华为开发者账号并选择本地 `.hap`，即可自动完成 UDID 绑定、申请证书签名并一键 `hdc install` 到设备。

### 方式二：让 AI 编程助手一键自动安装（推荐开发者/高效率）
如果你正在使用具备终端操作能力的 AI 助手（如 **Antigravity、Cursor、Claude Code、Cline、Windsurf** 等）：
1. 电脑安装好 **DevEco Studio**（确保自带 `hdc` 工具链，或至少一次通过 DevEco 登录账号生成过本机调试签名）；
2. 设备开启 **无线调试**（记下 `<设备IP>:<端口>`）或插入 USB，在项目中用 AI 打开本仓库目录并发送指令即可一键完成编译、签名与安装：
   ```text
   请使用当前电脑上的 DevEco Studio SDK、hvigorw 和 hdc 工具链，连接我的鸿蒙设备 192.168.x.x:xxxxx，编译 Clash Via的 signed HAP 并执行 hdc install -r 安装到设备上，最后拉起应用验证。
   ```

### 方式三：手动下载未签名 HAP 自签名并用 hdc 安装
1. 前往 [Releases v1.1.1](https://github.com/xyxkgjx/Clash-NEXT-for-HarmonyOS-NEXT/releases/tag/v1.1.1) 下载 `Clash-Via-v1.1.1-unsigned.hap` 及校验文件 `SHA256SUMS.txt`；
2. 使用华为开发者账号在 [AppGallery Connect](https://developer.huawei.com/) 或 DevEco Studio 中为目标设备 UDID 签发调试证书与 Profile（`.p12` / `.cer` / `.p7b`），利用 `hap-sign-tool` 对 `.hap` 完成签名得到 `Clash-Via-v1.1.1-signed.hap`；
3. 连接设备（USB 或无线 `hdc tconn <设备IP>:<端口>`）后运行安装：
   ```bash
   hdc install -r Clash-Via-v1.1.1-signed.hap
   ```

### 方式四：从源码通过 DevEco Studio 编译运行
1. 克隆仓库并拉取对应版本的 `mihomo` 核心源码（重新编译 `.a` 静态库时需要 Go 1.24+）：
   ```bash
   git clone https://github.com/xyxkgjx/Clash-NEXT-for-HarmonyOS-NEXT.git
   cd Clash-NEXT-for-HarmonyOS-NEXT
   git clone --depth=1 --branch v1.19.36 https://github.com/MetaCubeX/mihomo.git core/mihomo
   ```
   首次从源码构建时，在 PowerShell 设置 `DEVECO_SDK_HOME` 后运行 `.\core\scripts\build-core-ohos.ps1 -Arch all`，生成双架构静态库。
2. 使用 DevEco Studio 打开根目录，在 `File → Project Structure → Signing Configs` 登录华为账号并勾选 `Automatically generate signature`，点击右上角 **Run (`entry`)** 自动签名并部署到设备。

---

## 使用说明

1. **首次使用**　阅读使用须知与用户协议，导入并选中配置，在仪表盘点击「启动代理」，按系统提示授权 VPN。
2. **卓易通 / 出境易分流**　在「设置 → 连接与共享 → 网络与 VPN」中选择分应用代理模式并勾选对应容器，容器内应用将按同一模式分流。
3. **局域网共享**　仅在可信网络中开启「设置 → 连接与共享 → 局域网共享」。在接入设备的 Wi-Fi 设置中选择手动代理，按该设备的 IPv4 地址匹配共享页中的网段，填写对应的主机名和端口。
4. **换机与恢复**　在「设置 → 关于 → 帮助与文档 → 数据管理」中导出备份。恢复前先停止代理，输入备份密码，再确认替换现有配置和设置。
5. **意见反馈**　在「设置 → 关于 → 意见反馈」点击复制邮箱。

---

## 开源致谢与免责声明

- **核心驱动**：感谢 [MetaCubeX/mihomo](https://github.com/MetaCubeX/mihomo) 提供开源代理核心（GPL-3.0）。
- **规则与特性参考**：感谢 [ClashMetaForAndroid](https://github.com/MetaCubeX/ClashMetaForAndroid) 对 Geo 数据库结构与核心特性的开源参考贡献。
- **许可与免责**：本项目遵循 [GPL-3.0](LICENSE) 开源协议发布，**仅用于网络技术学习、科研实验与合规开发调试**。开发者不提供任何代理节点或网络加速服务，请严格遵守所在国家及地区的法律法规使用本软件。
