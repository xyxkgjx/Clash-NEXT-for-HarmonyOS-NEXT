<div align="center">

<img src="entry/src/main/resources/base/media/startIcon.png" alt="Clash NEXT Icon" width="108" height="108" />

# Clash NEXT for HarmonyOS NEXT

**基于现代化设计语言的纯血鸿蒙（HarmonyOS NEXT）原生 Mihomo / Clash Meta 代理客户端**

[![Platform](https://img.shields.io/badge/HarmonyOS%20NEXT-5.0%2B%20(API%2012%2B)-0A59F7?style=flat-square)](https://developer.huawei.com/)
[![Core](https://img.shields.io/badge/Mihomo-v1.19.35-10B981?style=flat-square)](https://github.com/MetaCubeX/mihomo)
[![Release](https://img.shields.io/badge/Release-v1.0.0-2563EB?style=flat-square)](https://github.com/xyxkgjx/Clash-NEXT-for-HarmonyOS-NEXT/releases/tag/v1.0.0)
[![License](https://img.shields.io/badge/License-GPL--3.0-orange?style=flat-square)](LICENSE)

</div>

---

## 简介

**Clash NEXT** 是专为纯血鸿蒙（HarmonyOS NEXT / OpenHarmony Stage 模型）打造的原生代理客户端。应用基于 `ArkTS` + `ArkUI` + `Node-API (C++)` 构建，内嵌最新 **`mihomo v1.19.35`** 核心与原生 `VpnExtensionAbility` 系统隧道，告别传统安卓移植版陈旧的列表堆砌界面，为平板、折叠屏与直板手机提供统一、现代、跟手的原生交互体验。

> 当前发行版本：**v1.0.0**（包含 `arm64-v8a` 真机与 `x86_64` 模拟器双架构核心）。

---

## 界面与体验设计亮点

- **现代响应式双形态布局**：
  - **宽屏 / 平板 / 折叠屏模式**（窗口宽度 >= 720vp）：采用可折叠左侧导航栏（支持展开文字模式与纯图标精简模式切换），右侧内容自适应居中与多列网格排布，左下角集成代理状态与实时网速快捷开关卡片。
  - **竖屏 / 手机模式**：底部原生五栏导航 + 顶部右上角快速启停状态胶囊，单手操作便捷，网速与开关状态实时同步。
- **精细化按钮级上下文反馈**：全局所有导航栏、选项卡、策略组胶囊、代理节点卡片、列表行与弹窗按钮均配备触摸按压视觉反馈（按主题与语义区分常规、强调、危险操作色），内置 10vp 滑动防误触取消阈值，滚动列表流畅不闪动。
- **自适应深浅主题与字体缩放**：支持跟随系统 / 浅色 / 深色模式切换，以及多档全局界面字体比例调节。
- **原生视觉与图标**：定制毛玻璃猫咪应用图标与全套线性/填充态矢量导航图标，卡片圆角、层次与间距贴合 HarmonyOS NEXT 设计规范。

---

## 核心功能说明

### 1. 仪表盘（Dashboard）
- **实时流量监控**：Canvas 绘制实时上下行速率折线图，展示累计下载/上传流量、活动连接数、内核内存占用与运行时长。
- **快速控制中心**：顶部 Hero 卡片一键启停 VPN 代理，支持实时切换 **规则（Rule）/ 全局（Global）/ 直连（Direct）** 出站模式，同步生效无需返回上级页面。
- **状态概览与快捷操作**：展示当前主策略组选中节点及延迟、激活订阅的流量使用进度条与到期时间，提供全部测延迟、更新订阅、查看日志、网络设置快捷入口。

### 2. 代理与提供者（Proxies & Providers）
- **Clash Verge 风格纯自适应多列网格**：根据屏幕与分屏宽度自动计算 1–4 列节点卡片，横竖屏与自由多窗无缝适配。
- **多分组连续浏览与联动**：顶部策略组胶囊支持快速定位，主体列表支持上下连续滑动浏览全部分组，粘性分组头随滚动同步切换当前激活组。
- **延迟测试与排序搜索**：支持按默认 / 名称 / 延迟排序、关键词实时过滤、单节点延迟点击测试与分组一键测试延迟，提供 Proxy / Rule Providers 状态查看与单个/全部更新。

### 3. 配置管理（Profiles）
- **多种导入方式**：
  - 订阅链接 URL 导入（支持自动获取流量用量与到期头信息、配置自动更新间隔）；
  - **剪贴板一键粘贴导入**（通过鸿蒙系统安全控件 `PasteButton` 读取剪贴板，无需申请全局剪贴板权限）；
  - **机场深度链接一键唤起导入**（支持 `clash://install-config?...` 等常见机场 Scheme）；
  - 本地 YAML 文件选择导入 & 手动编写空白配置。
- **内置 YAML 编辑器与校验**：支持在客户端内直接编辑 YAML 配置、实时语法校验、复制订阅链接、克隆与批量更新所有订阅。

### 4. 网络与分应用代理（Network & Access Control）
- **鸿蒙系统级 TUN 隧道**：基于 `VpnExtensionAbility` 接管系统流量，支持 `Mips` / `gVisor` / `Mixed` / `System` 网络栈切换、绕过私有网络、DNS 劫持、允许应用绕过、IPv6 与系统 HTTP 代理开关。
- **增强型分应用代理列表**：
  - 内置 80+ 常见纯血鸿蒙应用目录与对应图标（含 **卓易通**、**出境易** 等安卓容器快速标识）；
  - 自动探测设备已安装应用并优先展示，支持按「已安装 / 已选 / 自定义 / 浏览器 / 社交 / 影音 / 办公 / 生活 / 全部」筛选与搜索；
  - 支持在列表顶部直接添加任意自定义包名（`BundleName`），取消勾选后保留在「自定义」分类中以便随时复选或手动删除。

### 5. Meta 内核特性与覆写（Meta & Override）
- **规则与全局配置覆写**：支持在客户端层覆写 HTTP / Socks / Mixed / Redirect / TProxy / External Controller 端口、认证信息、Allow LAN、IPv6、日志级别、Hosts、DNS / Fake-IP / Fallback 策略，一键重置恢复默认。
- **Meta 内核专属开关**：支持 Unified Delay（统一延迟）、Geodata 模式、TCP 并发、Find Process Mode 与完整 Sniffer 域名嗅探配置。
- **内置 Geo 数据库**：内置 `geoip.metadb`、`geosite.dat` 与 `ASN.mmdb`，同时支持用户在页面中导入自定义 Geo 数据库文件替换更新。

### 6. 实时日志、连接管理与通知保活（Logs, Connections & Background）
- **实时日志与活动连接**：支持按 `INFO / WARNING / ERROR / DEBUG` 筛选、关键词搜索、暂停/恢复滚动、一键复制与清空；支持查看每个连接的规则命中与完整代理链并单独或全部断开。
- **后台持续任务与通知栏常驻**：代理开启时自动申请鸿蒙 `dataTransfer` 后台持续任务并推送常驻通知（兼容实时网速更新与普通通知降级），防止后台断连。
- **VPN 冲突与启动失败诊断**：若系统内已有其他 Clash / VPN 软件占用单 VPN 隧道，或发生授权拒绝等异常，启动失败时自动检测并弹窗说明具体原因与错误码。

### 7. 多语言支持（i18n）
- 内置 **61 种语言** 本地化支持（简体中文、繁体中文、English、日本語、한국어 等），设置内提供支持双语检索的语言选择器，可独立切换或跟随系统语言。

---

## 安装说明（非应用市场侧载指南）

> **为什么需要手动签名安装？**
> 由于网络代理工具的特殊性，**Clash NEXT 目前无法上架华为鸿蒙应用市场（AppGallery）**。而纯血鸿蒙（HarmonyOS NEXT）采用严格的应用签名校验机制，任何外部 `.hap` 安装包均须使用匹配目标设备 UDID 的调试/开发证书签名后方可通过 `hdc` 安装运行；**因此本仓库 Release 仅提供纯净未签名的标准安装包 `Clash-NEXT-v1.0.0-unsigned.hap`**（不包含开发者个人设备签名），请按下方任一方式完成自签名与安装。

### 方法一：下载 Release 未签名 HAP 自签名安装（推荐普通用户）

1. **下载安装包**
   - 前往 [Releases v1.0.0](https://github.com/xyxkgjx/Clash-NEXT-for-HarmonyOS-NEXT/releases/tag/v1.0.0) 下载 `Clash-NEXT-v1.0.0-unsigned.hap`（内置 `arm64-v8a` 真机 + `x86_64` 模拟器双架构原生核心）及校验文件 `SHA256SUMS.txt`。
2. **设备开启调试模式**
   - 在鸿蒙 NEXT 手机或平板进入 **「设置 → 关于本机」** 连续点击版本号开启**开发者模式**；
   - 进入 **「设置 → 系统 → 开发者选项」**，开启 **USB 调试**（或同一局域网下开启 **无线调试** 并记下 IP 与端口）。
3. **对未签名 HAP 进行本地签名**
   - 注册免费的华为开发者账号，在 [AppGallery Connect](https://developer.huawei.com/) 或 DevEco Studio 中绑定你的设备 UDID 申请调试证书与 Profile（`.p12` / `.cer` / `.p7b`），使用 DevEco Studio 或华为官方 `hap-sign-tool`（或社区鸿蒙自签名工具）对 `Clash-NEXT-v1.0.0-unsigned.hap` 完成重签名，得到 `Clash-NEXT-v1.0.0-signed.hap`。
4. **通过 `hdc` 安装到设备**
   - USB 连接（或无线配对连接 `hdc tconn <设备IP>:<端口>`）后执行：
     ```bash
     hdc install -r Clash-NEXT-v1.0.0-signed.hap
     ```

### 方法二：从源码通过 DevEco Studio 自动签名编译安装（推荐开发者）

1. **准备开发与构建环境**
   - 安装 **DevEco Studio**（包含 HarmonyOS NEXT API 12 / 5.0.0+ SDK 与 `hdc` 工具链）；
   - 安装 **Go 1.24+**（仅重新编译 Go 核心时需要）。
2. **克隆源码并拉取 `mihomo` 内核**
   ```bash
   git clone https://github.com/xyxkgjx/Clash-NEXT-for-HarmonyOS-NEXT.git
   cd Clash-NEXT-for-HarmonyOS-NEXT
   git clone --depth=1 --branch v1.19.35 https://github.com/MetaCubeX/mihomo.git core/mihomo
   ```
3. **交叉编译原生 Go 核心静态库**
   在 Windows PowerShell 中设置 `DEVECO_SDK_HOME` 并运行编译脚本（输出 `libclash.a` 到 `entry/src/main/cpp/prebuilt/`）：
   ```powershell
   $env:DEVECO_SDK_HOME = "C:\Program Files\Huawei\DevEco Studio\sdk" # 请按实际安装路径修改
   .\core\scripts\build-core-ohos.ps1 -Arch all
   ```
   *(若仅真机调试，可将 `-Arch all` 改为 `-Arch arm64` 加快编译)*
4. **自动签名并运行**
   - 使用 DevEco Studio 打开项目根目录；
   - 连接鸿蒙真机或启动模拟器，打开 `File → Project Structure → Signing Configs`，登录华为账号并勾选 **`Automatically generate signature`**；
   - 点击右上角 **Run (`entry`)** 即可自动完成编译、签名与真机部署。

---

## 使用注意事项

1. **首次开启 VPN 授权**：点击启动代理时系统会弹出「创建 VPN 连接」授权提示，请点击允许；开启前请确保已关闭手机/平板上其他正在运行的 VPN 或代理软件，以免产生单 VPN 隧道冲突。
2. **卓易通容器内安卓应用分流**：鸿蒙系统将卓易通内安装的安卓应用统一运行在容器 `com.droi.tong` 中；在「设置 → 网络与 VPN → 分应用包名列表」中可直接勾选「卓易通」或「出境易」整体代理/绕过。
3. **快速导入订阅**：若在安卓容器浏览器中点击机场「一键导入 Clash」无法直接拉起鸿蒙原生应用，可先在网页复制 Clash 订阅链接或配置内容，然后打开 Clash NEXT 进入「配置」页点击 **「粘贴」** 按钮一键导入。

---

## 开源致谢与免责声明

- **核心驱动**：感谢 [MetaCubeX/mihomo](https://github.com/MetaCubeX/mihomo) 提供强大的开源代理核心（GPL-3.0）。
- **规则与数据库参考**：感谢 [ClashMetaForAndroid](https://github.com/MetaCubeX/ClashMetaForAndroid) 开源项目对 Geo 数据库结构与核心特性的参考贡献。
- **许可与免责**：本项目遵循 [GPL-3.0](LICENSE) 开源协议发布，**仅用于网络技术学习、科研实验与合规开发调试用途**。开发者不提供任何代理节点服务，请遵守所在国家及地区的法律法规使用本软件。
