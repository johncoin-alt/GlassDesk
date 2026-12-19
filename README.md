# GlassDesk

**一键把凌乱 Windows 变成通透水晶玻璃极简桌面（Windows 10 / 11）**

> 让凌乱的 Windows 桌面在 1 分钟内变得极简通透：所有文件零丢失自动归档、底部换上高透烟熏水晶玻璃 Dock 栏 + 256×256 高清弹出式大图标网格，并支持可选的开源 macOS 丝滑窗口动画与一键完整还原。

---

## 核心特性

- **零删除智能桌面归类**：自动将桌面零散文件、文件夹和快捷方式按规则归类到 5 大目录（`AI与开发` / `学习与文档` / `创作与日常工具` / `游戏与娱乐` / `待整理归档`），并生成 `manifest.json` 回滚清单，随时一键还原。
- **烟熏水晶玻璃皮肤 (`FrostedGlass`)**：基于 Qt 三段式玻璃渐变 + Windows 原生 Aero 模糊，自带 1px 顶部高光折射边与 22px 胶囊圆角，通透贴合任意深色/浅色壁纸，彻底告别灰黑和廉价白雾塑料感。
- **256×256 高清图标引擎**：
  - 调用 Windows Shell `IShellItemImageFactory` 提取原生 256×256 高清 PNG，彻底解决高分屏图标发糊；
  - 自动检测并裁掉独立游戏/老软件外圈的 48px 透明黑框/白边，高清等比放大填满画布；
  - 自动把「计算机」替换为原生 Windows 11「此电脑」图标，把 Chrome 裁成平滑纯圆图标。
- **底部任务栏自动隐藏（防消息弹窗打扰）**：自动开启 Windows 原生任务栏自动隐藏（图标居中），并关闭任务栏应用闪烁提醒（`TaskbarFlashing=0`），防止微信/QQ 等软件来消息时强行把任务栏顶出来卡住，只有鼠标移到屏幕最底边时才会呼出（可通过 `-NoAutoHideTaskbar` 跳过，一键还原时自动恢复）。
- **后台内存深度瘦身**：自动关闭 BitDock 未使用的桌面小组件、预加载启动台、搜索与日历后台进程，将整体内存占用压低约 **45%～50%**（从 ~500 MB 降至 ~280 MB）。
- **稳妥的开机自启与拖拽修复**：通过 Windows 启动文件夹 (`shell:startup`) 配置带正确工作目录的开机自启，并以普通用户权限通过 `explorer.exe` 启动，避免 UIPI 权限隔离导致的拖拽失效。
- **可选 macOS 丝滑窗口动画**：一键调用官方 `winget` 安装高口碑开源工具 **Windhawk**，并自动为 `MacOS Minimize Animation`（11 万+ 用户）写入最优 **Direct2D `modern` 引擎 + 双屏支持 + 向底部 Dock 流动** 参数（后台仅占 ~12–25 MB 内存）。
- **试运行预览 & 一键还原**：支持 `-DryRun` 仅预览分类计划不移动任何文件，支持 `Restore-Desktop.ps1` 一键完整回滚。

---

## 环境要求

- Windows 10 (1903+) 或 Windows 11
- Windows PowerShell 5.1+（系统自带）
- `winget`（Windows 11 默认自带，用于从官方渠道安装 BitDock / Windhawk）

---

## 快速开始

### 方式一：双击交互菜单（最简单）

> ⚠️ **重要提示**：请务必 **右键点击 `Start.bat` → 选择「以管理员身份运行」**（确保安装软件、写入 Windhawk 动画参数及在 D 盘创建归档目录时权限完整无报错）。

1. 下载本仓库（点击右上角 `Code` → `Download ZIP` 并解压，或 `git clone`）。
2. **右键以管理员身份运行**根目录下的 **`Start.bat`**。
3. 根据菜单提示选择：
   - `[1]` 一键整理桌面 + 配置烟熏水晶玻璃 Dock + 256px 高清图标
   - `[2]` 试运行预览 (`DryRun`)，先看分类计划、不动任何文件
   - `[3]` 安装 Windhawk + 配置 macOS 丝滑窗口动画（可选）
   - `[4]` 一键完整还原桌面文件与原始配置

### 方式二：PowerShell 命令行（支持自定义参数）

```powershell
# 1. 先试运行预览，查看归类计划（不移动任何文件）
.\scripts\Optimize-Desktop.ps1 -DryRun

# 2. 执行一键整理与水晶玻璃 Dock 配置（默认自动隐藏原生底部任务栏）
#    可通过 -KeepOnDesktop 指定保留在桌面/副屏上的快捷方式，或加 -NoAutoHideTaskbar 保留常驻任务栏
.\scripts\Optimize-Desktop.ps1 -KeepOnDesktop @("Google Chrome.lnk") -HideSystemIcons

# 3. （可选）安装 Windhawk 并配置 macOS 丝滑窗口动画
.\scripts\Install-MacAnimations.ps1

# 4. 随时一键完整还原桌面与原始配置
.\scripts\Restore-Desktop.ps1
```

---

## 目录结构

```text
GlassDesk/
├── Start.bat                           # 双击交互式中文启动菜单
├── scripts/
│   ├── Optimize-Desktop.ps1            # 核心脚本：归类、256px 高清图标、玻璃皮肤、内存瘦身、自启
│   ├── Install-MacAnimations.ps1       # 可选脚本：安装 Windhawk 并写入最优 macOS 窗口动画参数
│   └── Restore-Desktop.ps1             # 一键还原：根据 manifest.json 恢复桌面文件与原始配置
├── skins/
│   └── FrostedGlass/
│       └── Background.xml              # 独立可复用的 BitDock 烟熏水晶玻璃皮肤样式
├── LICENSE                             # MIT 开源协议
└── README.md
```

---

## 使用小贴士（FAQ）

- **如何在 Dock 栏里新建分类，而不在桌面上产生文件夹图标？**
  - **在桌面新建**：在桌面空白处 `右键 → 新建 → 文件夹`，只会在桌面上生成普通文件夹；
  - **在 Dock 栏新建分组**：在 Dock 栏空白处 `右键 → 添加图标 → 网格菜单`（或 `列表菜单`），该分组仅保存在 BitDock 内部配置中，**绝不会在桌面上生成任何图标**；
  - **建真实归档子目录**：直接在归档目录（如 `D:\DesktopArchive`）内新建子文件夹，同样不会出现在桌面上。
- **如何防止不小心把 Dock 图标拖丢？**
  - 调整好顺序后，右键点击 Dock 空白处 → 勾选 **「锁定图标」**，即可避免误拖删除快捷项。
- **装完 Windhawk 动画后，为什么已经开着的浏览器没有动画？**
  - Windhawk 动画模块在软件进程启动时加载；把装插件前就已经开着的浏览器（如 Chrome）彻底退出重开一次，或重启电脑后即可全部生效。

---

## 安全与合规声明

- **完全合法合规**：本工具箱仅调用微软官方 `winget` 安装第三方软件的官方正版安装包（Microsoft Store 版 BitDock、GitHub 官方发行版 Windhawk），仅通过公开配置文件与官方皮肤机制进行美化，**不包含任何破解、篡改二进制文件或绕过授权的行为**。
- **零文件删除**：整理桌面时仅执行安全的目录移动与公共快捷方式复制，自动跳过系统文件（`desktop.ini`）与临时锁文件（`~$*`、`*.dwl*`），并完整记录 `manifest.json` 供随时还原。
- **透明开源**：所有脚本均为明文 PowerShell 与 XML，MIT 协议开源，欢迎审阅源码或提交 PR 改进分类规则与玻璃皮肤样式。

---

## License

[MIT License](LICENSE) © 2026 johncoin-alt
