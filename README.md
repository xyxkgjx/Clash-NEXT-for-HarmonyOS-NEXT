<div align="center">

<img src="entry/src/main/resources/base/media/launch_rounded.png" alt="Clash NEXT Icon" width="108" height="108" />

# Clash NEXT for HarmonyOS NEXT

**HarmonyOS NEXT 原生代理客户端**

[![Platform](https://img.shields.io/badge/HarmonyOS%20NEXT-5.0%2B%20(API%2012%2B)-0A59F7?style=flat-square)](https://developer.huawei.com/)
[![Core](https://img.shields.io/badge/Core-Mihomo-10B981?style=flat-square)](https://github.com/MetaCubeX/mihomo)
[![Release](https://img.shields.io/badge/Release-v1.0.3-2563EB?style=flat-square)](https://github.com/xyxkgjx/Clash-NEXT-for-HarmonyOS-NEXT/releases/tag/v1.0.3)
[![License](https://img.shields.io/badge/License-GPL--3.0-orange?style=flat-square)](LICENSE)

</div>

---

## 简介

**Clash NEXT** 是为 HarmonyOS NEXT 开发的原生代理客户端，内置 Mihomo 内核。应用采用 ArkTS 和 ArkUI 构建，通过系统 VPN 接口管理连接，适配手机、折叠屏、平板和鸿蒙电脑。

[下载 v1.0.3](https://github.com/xyxkgjx/Clash-NEXT-for-HarmonyOS-NEXT/releases/tag/v1.0.3) · [安装说明](#安装说明) · [反馈问题](https://github.com/xyxkgjx/Clash-NEXT-for-HarmonyOS-NEXT/issues)

## 界面设计

### 先看连接状态，再看流量变化

打开仪表盘，顶部卡片显示代理状态、当前配置和运行时长。你可以在这里启停代理、切换模式，也可以向下查看实时流量曲线、当前节点和订阅余量。

### 随窗口宽度调整布局

手机竖屏下，常用页面集中在底部导航栏，顶部保留网速和代理开关。展开折叠屏或在平板、电脑上使用宽窗口时，导航移到左侧，信息卡片并排显示。侧栏还可以收起，只保留图标。

### 自定义外观

在「设置 → 通用 → 应用外观」中，可以跟随系统或单独选择深浅主题，调整字号，分别开关渐变背景和通透质感。背景透明度默认 40%，可在 0% 到 100% 之间调整，也可以一键恢复默认值。

## 核心功能

| 功能 | 可以做什么 |
| --- | --- |
| 代理控制 | 在规则、全局和直连模式间切换。通过桌面服务卡片、应用图标快捷操作或流量通知启停代理。 |
| 配置管理 | 从订阅地址、剪贴板或本地 YAML 文件导入配置，也可以手动编写。支持编辑、校验、批量更新和运行中切换配置。 |
| 分应用代理 | 指定哪些应用使用代理，或让选中的应用绕过代理。支持按应用名称查找和手动添加包名。 |
| 连接与共享 | 网络异常中断后可自动尝试恢复连接。在可信网络中，可向同一局域网或热点下的设备共享代理。 |
| 流量统计 | 分别查看本次连接、今日和累计的上传与下载量，并查看订阅用量和到期时间。 |
| 日志与连接 | 按级别筛选日志、搜索关键词，查看活动连接详情或断开指定连接。 |
| 数据迁移 | 用自设密码将配置和设置导出为加密文件。恢复前可核对导出时间、应用版本、配置数量和名称。 |

---

## 安装说明

从 [Releases](https://github.com/xyxkgjx/Clash-NEXT-for-HarmonyOS-NEXT/releases/latest) 下载未签名安装包 `Clash-NEXT-v1.0.3-unsigned.hap` 和校验文件 `SHA256SUMS.txt`。安装包同时包含 `arm64-v8a` 和 `x86_64`，请使用自己的设备签名安装。

<details>
<summary>方式一：使用开源软件一键签名安装（推荐普通用户）</summary>

适合不安装 DevEco Studio 的用户，通过开源鸿蒙侧载签名工具完成一键签名与安装：
1. 从 [Releases v1.0.3](https://github.com/xyxkgjx/Clash-NEXT-for-HarmonyOS-NEXT/releases/tag/v1.0.3) 下载 `Clash-NEXT-v1.0.3-unsigned.hap`；
2. 设备开启 **开发者模式** 与 **USB 调试 / 无线调试**，连接到电脑；
3. 下载社区开源一键签名安装工具（如 GitHub 搜索支持 HarmonyOS NEXT 的开源 **Install-HAP / 鸿蒙自签名安装器** 或 `hap-sign-tool` 图形封装工具），在工具内登录华为开发者账号并选择本地 `.hap`，即可自动完成 UDID 绑定、申请证书签名并一键 `hdc install` 到设备。

</details>

<details>
<summary>方式二：让 AI 编程助手一键自动安装（推荐开发者/高效率）</summary>

如果你正在使用具备终端操作能力的 AI 助手（如 **Antigravity、Cursor、Claude Code、Cline、Windsurf** 等）：
1. 电脑安装好 **DevEco Studio**（确保自带 `hdc` 工具链，或至少一次通过 DevEco 登录账号生成过本机调试签名）；
2. 设备开启 **无线调试**（记下 `<设备IP>:<端口>`）或插入 USB，在项目中用 AI 打开本仓库目录并发送指令即可一键完成编译、签名与安装：
   ```text
   请使用当前电脑上的 DevEco Studio SDK、hvigorw 和 hdc 工具链，连接我的鸿蒙设备 192.168.x.x:xxxxx，编译 ClashMeta（Clash NEXT）的 signed HAP 并执行 hdc install -r 安装到设备上，最后拉起应用验证。
   ```

</details>

<details>
<summary>方式三：手动下载未签名 HAP 自签名并用 hdc 安装</summary>

1. 前往 [Releases v1.0.3](https://github.com/xyxkgjx/Clash-NEXT-for-HarmonyOS-NEXT/releases/tag/v1.0.3) 下载 `Clash-NEXT-v1.0.3-unsigned.hap` 及校验文件 `SHA256SUMS.txt`；
2. 使用华为开发者账号在 [AppGallery Connect](https://developer.huawei.com/) 或 DevEco Studio 中为目标设备 UDID 签发调试证书与 Profile（`.p12` / `.cer` / `.p7b`），利用 `hap-sign-tool` 对 `.hap` 完成签名得到 `Clash-NEXT-v1.0.3-signed.hap`；
3. 连接设备（USB 或无线 `hdc tconn <设备IP>:<端口>`）后运行安装：
   ```bash
   hdc install -r Clash-NEXT-v1.0.3-signed.hap
   ```

</details>

<details>
<summary>方式四：从源码通过 DevEco Studio 编译运行</summary>

1. 克隆仓库并拉取对应版本的 `mihomo` 核心源码（重新编译 `.a` 静态库时需要 Go 1.24+）：
   ```bash
   git clone https://github.com/xyxkgjx/Clash-NEXT-for-HarmonyOS-NEXT.git
   cd Clash-NEXT-for-HarmonyOS-NEXT
   git clone --depth=1 --branch v1.19.35 https://github.com/MetaCubeX/mihomo.git core/mihomo
   ```
   首次从源码构建时，在 PowerShell 设置 `DEVECO_SDK_HOME` 后运行 `.\core\scripts\build-core-ohos.ps1 -Arch all`，生成双架构静态库。
2. 使用 DevEco Studio 打开根目录，在 `File → Project Structure → Signing Configs` 登录华为账号并勾选 `Automatically generate signature`，点击右上角 **Run (`entry`)** 自动签名并部署到设备。

</details>

---

## 使用说明

1. **首次连接**　在「配置 → 新建配置」中导入并选中配置，返回仪表盘点击「启动代理」，按系统提示授权 VPN。
2. **分应用设置**　进入「设置 → 连接与共享 → 网络与 VPN」，选择要代理或绕过的应用。使用卓易通或出境易时，可直接选择对应的容器应用。
3. **局域网共享**　在可信网络中开启「设置 → 连接与共享 → 局域网共享」。在接入设备的 Wi-Fi 设置中选择手动代理，按接入设备的 IPv4 地址匹配共享页中的网段，填写对应的主机名和端口。
4. **换机与恢复**　在「设置 → 关于 → 帮助与文档 → 数据管理」中导出备份。恢复前请先停止代理，核对备份信息后再确认替换现有配置和设置。
5. **意见反馈**　通过 [GitHub Issues](https://github.com/xyxkgjx/Clash-NEXT-for-HarmonyOS-NEXT/issues) 提交问题，或在「设置 → 关于 → 意见反馈」中复制邮箱。请隐去截图和日志里的订阅地址、密码及令牌。

---

## 开源致谢与免责声明

- **核心驱动**：感谢 [MetaCubeX/mihomo](https://github.com/MetaCubeX/mihomo) 提供开源代理核心（GPL-3.0）。
- **规则与特性参考**：感谢 [ClashMetaForAndroid](https://github.com/MetaCubeX/ClashMetaForAndroid) 对 Geo 数据库结构与核心特性的开源参考贡献。
- **许可与免责**：本项目遵循 [GPL-3.0](LICENSE) 开源协议发布，**仅用于网络技术学习、科研实验与合规开发调试**。开发者不提供任何代理节点或网络加速服务，请严格遵守所在国家及地区的法律法规使用本软件。
