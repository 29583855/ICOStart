# ICOStart macOS 与 Linux 开发计划及进度

编制日期 2026-12-06。对照版本为 Windows 预览版 `v0.1.0-preview.20261206.1`，提交 `452b752`。本计划以用户能把现有面板带到另一台电脑，并能找回、编辑、启动其中的项目为首个交付目标。

## 进度与执行顺序

截至 2026-12-06，已完成共享模型的 Windows 双架构往返验证。下一次目标机验收从 A2、A3 启动桌面样机开始，再运行 A4 的同一份数据样本。`[x]` 的证据及适用平台见各项记录，两端功能须分别验收。

| 里程碑 | 前置条件 | 交付给使用者的结果 |
| --- | --- | --- |
| A 工具链与桌面能力 | 已盘点 Windows 基线 | Mac 与 Linux 各有一个可启动、可退出、可再次唤回的样机 |
| B 数据与迁移 | A 的工具链可用 | 用同一份脱敏备份在三个系统往返，原始入口和排序可核对 |
| C 日常启动器 | A、B | 导入备份后可修复路径、搜索、启动、整理图标，窗口支持换肤与分页 |
| D 桌面集成 | A，接入 C | 托盘、边缘唤回、热键和任务按实际桌面能力工作 |
| E 发布候选 | B、C、D | 两端的安装包在干净系统上通过安装、升级、迁移与卸载验证 |

## 基线与建议路线

- [x] P1 核对源码边界。`src/Domain/Domain.Model.pas` 保存栏目、图标、热键和皮肤配置，仍引用 `Vcl.Graphics.TColor`。`Services.ItemTree` 与 `Services.Categories` 的业务规则适合优先复用。`Windowing.EdgeAutoHide` 以矩形计算位置，可与系统窗口操作分开测试。证据为 `452b752` 中同名单元。
- [x] P2 核对数据协议。配置使用 `schemaVersion=1`。`Services.Backup` 当前写出 `formatVersion=2` 的 ZIP，包含 `manifest.json`、`profile.json` 及按哈希命名的资源。`Services.VStart6` 通过 Windows `StgOpenStorage` 读取 `.vbk6`。证据为 `Domain.Model`、`Services.Backup`、`Services.VStart6` 与 `VStart6BackupSmoke`。
- [x] P3 核对界面与测试入口。主窗 DFM、`App.MainForm`、`App.UiButtons`、`App.GlassEdit` 负责现有绘制和鼠标行为。`scripts/Build-Release.ps1` 与 `scripts/Test-Release.ps1` 的目标为 Win32、Win64。Windows 发布包、`tests` 及 `fixtures` 是后续对照基线。

建议沿用 Delphi 12.3 和 Object Pascal，共享数据模型、排序、搜索、分页和备份规则。保留现有 Windows VCL 入口，给 macOS 和 Linux 增加桌面入口和平台适配单元。macOS 优先验证 FireMonkey；Linux 优先验证同版本 Delphi、Linux 桌面后端 FMXLinux、目标发行版及再分发条件。如果 Linux 图形原型或授权无法落地，再用同一份样本验证 Lazarus/LCL 与共享单元的兼容成本。A 阶段记录实测结果后确定工程结构。新增原生 C++ 桥接代码统一使用 C++14，函数使用带日期的中文注释，修改旧文件保留原编码。

首轮候选环境为 Apple Silicon Mac、Ubuntu 24.04 LTS x86_64。Linux 分开记录 GNOME Wayland、可用的 X11 会话，并补测 KDE Plasma Wayland。Intel Mac 与 Linux ARM64 分列扩展目标，依据工具链和实机结果确定支持范围。最低 macOS 版本在 A2 确认后写入发布矩阵。

## A · 先验证能构建、能交互、能唤回

- [ ] A1 清点 Delphi 版本和已安装目标、SDK、PAServer、Mac 构建机、Linux 编译与调试环境。记录每端从干净检出到显示窗口的命令、目标架构、第三方运行库及授权条件。
- [ ] A2 在 Apple Silicon 上运行 `.app` 样机。显示中文、透明背景与自绘按钮，验证窗口拖动、缩放、Retina 绘制以及 Finder 再次打开唤回同一窗口。记录 macOS、SDK 和最低部署版本。
- [ ] A3 在 Linux 的 X11 和 Wayland 会话分别运行同一交互样机。记录透明窗口、屏幕工作区、定位、拖放、后台热键、托盘及鼠标移回边缘的实测结果，注明桌面、会话及 portal 后端。
- [ ] A4 用小型控制台程序在两端编译 `Domain.Model`、栏目树及贴边位置算法。核对时间、Unicode、集合排序和颜色序列化。根据实测列出可直接共享、需抽取、需平台实现的单元并确定 GUI 路线。

本轮已验收的子项（2026-12-06）

- [x] A1.2 下载与本机 Delphi 12.3 构建号 `23.0.55362.2017` 匹配的官方离线 ISO 到 `tool/RADStudio_123_2017_E9E8FB1D4F9F.iso`。镜像内安装器的 Windows Authenticode 状态为 `Valid`，签名主体为 Idera, Inc.。已添加 `scripts/Install-DesktopTargets.ps1`，参数 `-CatalogFile` 指向挂载镜像内的 `.gof`。脚本分别请求两个目标组件，并检查编译器文件。
- [x] A3.1 将 Ubuntu 官方 `ubuntu-base-24.04.5-base-amd64.tar.gz` 与发布的 SHA-256 `e77b6f10c2590cef872b33ee9f635a0e3fd1f57fb074c0e52b5c7f56147a0c86` 核对后，导入本机 WSL 发行版 `ICOStart-Noble`，存储于 `tool/ubuntu-noble`。已实测 x86_64，安装 glibc 开发库、GTK 3、Mesa、binutils 和 Xvfb，并验证 Xvfb 的 X11 套接字。
- [x] A4.2 在上述 Ubuntu 中用 Free Pascal 3.2.2 实编现有 `Domain.Model`，编译停在 `System.SysUtils`。现有工程也依赖 `System.JSON`、`System.Zip` 和 FMX 控件。改走 LCL 路线需要移植共享单元及界面。
- [ ] A1.3 完成 GetIt 提权安装并复核 `dcclinux64.exe` 与 `dccosxarm64.exe`。在线方式在安装 `OSX and Linux Common Files` 时失败。改用已下载的离线介质后，Windows 弹出 GetIt 管理员确认窗口。确认后继续构建，分别记录 SDK、FMXLinux、最终文件及实机结果。

- [x] A1.1 已核对 Delphi 12.3 主机工具链。Win64 编译器可运行。实际构建 `OSXARM64` 和 `Linux64` 均返回 MSB6004，分别缺 `dccosxarm64.exe` 和 `dcclinux64.exe`。当前 SDK / 远程配置中未找到可用目标。WSL 中能启动 Docker Desktop 的 Linux x86_64 环境，但其中未找到 `fpc`、`gcc`、`Xorg` 或 `weston`。目标机运行库、FMXLinux 许可、最低部署版本仍待核实。
- [x] A2/A3 共用样机工程与可重复构建入口已建立。Win64 实测启动、进入消息循环、收到关闭请求后以状态 0 退出。界面含透明度切换、标题拖动和尺寸调整，Mac 与 Linux 的交互和再次打开行为仍待验证。
- [x] A4.1 共享数据、栏目树及边缘计算已通过 Windows 双架构测试。包含负坐标显示器和 UTC 日期往返。目标桌面验收仍使用同一 `fixtures/portable-profile.json`。

## B · 配置、备份与跨系统迁移

- [x] B1 从 `Domain.Model` 抽出中性的颜色、路径和热键表示。2026-12-06，Win32、Win64 的 `PortableCoreSmoke` 均通过。样本 `fixtures/portable-profile.json` 覆盖中文、空格、空栏目、嵌套项和排序、相对路径、皮肤、原始热键值与 UTC 时间，读写两轮均通过。
- [ ] B2 替换 `Infrastructure.ProfileStore` 对 `LOCALAPPDATA`、`MoveFileEx` 的依赖。macOS 使用用户 Application Support，Linux 遵循 XDG 配置和数据目录。验证首次启动、并发启动、写入中断、还原点和损坏配置恢复。
- [ ] B3 对齐 Windows 备份的版本检查、条目白名单、资源哈希与大小限制。恢复前预检，在临时目录验证后替换。用缺资源、哈希错误和损坏 ZIP 验证失败后旧面板仍可用。
- [ ] B4 实现路径重新定位。保留 Windows 盘符、环境变量、`.lnk`、系统对象及原始参数；在本机不可启动时显示原因和「重新定位」。新绑定按平台保存。用一次 Windows → Mac → Linux → Windows 往返验证每端绑定和原始字段的保留情况。
- [ ] B5 为 `.vbk6` 接入跨平台复合文档读取器，复用已有字段规则。按同一实物样本对照 Windows 的栏目数、项目数、参数、工作目录、内含快捷方式和拒绝原因。提供先在 Windows 转为 `.icostart-backup` 的迁移路径；在直接导入实测通过后更新支持表。
- [ ] B6 用脱敏样本做三端两两双向导出与恢复。逐项核对资源字节、中文名称、透明度、排序、路径与重复导入结果；为旧 Windows 读写后可能丢失的平台绑定明确兼容策略并测试。

- [x] B2.1 抽取配置、日志和恢复资源目录。macOS 的配置位于 `~/Library/Application Support/ICOStart/profiles/default`，日志位于 `~/Library/Logs/ICOStart`。Linux 分别读取 `XDG_CONFIG_HOME`、`XDG_DATA_HOME` 和 `XDG_STATE_HOME`，缺省使用 `~/.config`、`~/.local/share`、`~/.local/state`。Windows 桌面样机使用独立测试配置。
- [x] B2.2 保存使用同目录唯一临时文件并替换目标文件。Win32/Win64 实测损坏配置保留、拒绝高版本、目标锁定时旧文件保留、清理临时文件和还原点保留最近 20 份。并发启动、POSIX 替换以及真实写入中断仍待验收。
- [x] B3.1 已把原生 ZIP 恢复接入 FMX。恢复使用同一个打开的 ZIP 进行预检和提取。Windows 双架构 `BackupAssetsSmoke` 通过 v1 兼容、去重、资源恢复、资源篡改拒绝、业务引用错误拒绝及保存失败回滚。
- [x] B4.1 文件重新定位写入项目的 `legacyMetadata.icostartDesktopBindings`。原始 `target`、参数和工作目录继续保留。双架构 `PortableCoreSmoke` 分别写入 Mac 和 Linux 绑定，验证模型读写后两端绑定及原始 Windows 路径。样机列表可选中文件并重新定位。实际在目标系统启动与旧发布版往返留给 B4/B6。

## C · 重建用户每天操作的主界面

- [ ] C1 移植自绘标题、可拖动标题区、圆角、全窗背景、透明度、提示与四边拉伸。用浅色及深色背景，在普通与高 DPI、多显示器下对照 Windows 截图验证字色、命中区域和最小尺寸。
- [ ] C2 实现栏目行、末尾加号、溢出时的左右箭头与栏目右键菜单。添加、重命名、移动、锁定、删除并重启，核对顺序与锁定状态。
- [ ] C3 实现网格、页点和滑动。空白处拖动预览相邻页，短拖回弹、越过阈值翻页，点页点或按方向键可切换。分别验证首尾页、窗口改宽、连续翻页和图标拖动排序。
- [ ] C4 实现固定宽度搜索、中文输入法、单击或双击启动、图标悬停和右键编辑名称、位置、参数、工作目录。通过 Finder 与 Linux 文件管理器拖入文件、文件夹及多个项目，再验证重启后的结果。
- [ ] C5 实现面板文件夹、返回上级、跨栏目移动、选区与多选。区分启动应用、打开文档、URL、文件夹以及文本动作；测试路径含空格或中文时的参数边界和失败提示。
- [ ] C6 接入资源目录、皮肤预览及系统图标。`.app` 使用包内资源，Linux 按安装目录查找。把包移到另一台机器，验证内置背景、图标、动态按钮颜色以及自定义背景恢复。
- [ ] C7 对照 `App.Commands`、Windows 标题及底部菜单，逐项走通设置、添加、热键、任务、电源和关于窗口。记录「入口 → 对话框 → 操作结果」，验证空白处关闭浮层与键盘焦点返回。

## D · 分别完成 macOS 与 Linux 桌面集成

| 行为 | macOS 实施方向 | Linux 实施方向 | 验收动作 |
| --- | --- | --- | --- |
| 唤回同一面板 | 菜单栏状态项、应用重新打开事件 | 单实例通信、桌面入口及可用的状态项 | 关闭主窗后再次打开应用，只显示已有实例 |
| 贴边自动隐藏 | 依据可用屏幕区域定位，避开 Dock 与菜单栏 | X11 验证窗口定位；Wayland 按合成器能力验证边缘感应 | 每条边连续进出三次，显示器移除后仍可唤回 |
| 全局热键与发送文本 | 分开验证注册热键与发送输入所需权限 | 优先探测 GlobalShortcuts portal；按会话测试已授权快捷键 | 冲突、拒绝授权、会话重启均给出可操作提示 |
| 平台目标 | `.app`、文档、目录、URL 与本机图标 | `.desktop`、可执行文件、目录、URL 与图标主题 | 文件管理器拖入后启动正确，保留参数边界 |

- [ ] D1 完成两端单实例、托盘或菜单栏与显隐生命周期。验证登录后启动、关闭到托盘、重新运行唤回、主动退出。托盘宿主缺失时保留可见窗口或可用的重新打开入口。
- [ ] D2 移植四边收缩和展开动画。手动验证菜单打开、调整大小、拖动图标、切换显示器和休眠唤醒。若会话无法提供可靠的边缘触发，使用已验证的快捷键或桌面入口唤回，设置页说明该会话的行为。
- [ ] D3 完成显示面板热键、项目热键、发送文本及冲突提示。Mac 区分 Command 和 Control，Linux 验证 portal 授权与撤销。发送输入不可用时提供复制文本操作；未授权入口提示具体原因。
- [ ] D4 对照现有任务管理界面定义触发时间、启停、睡眠错过和重复触发规则。分别验证面板显示、隐藏到托盘、进程退出三种状态，并在界面标明执行范围。
- [ ] D5 映射本机可用的系统入口、电源和登录自启操作。按能力启用菜单，执行前确认，权限拒绝后保留面板可用。自动化用替代执行器核对请求，在专用测试机上完成实际操作验收。

## E · 验收、打包与发布

- [ ] E1 从 `tests` 迁移栏目树、配置、备份、路径、边缘位置计算用例。Windows 两个架构继续回归；macOS 和 Linux 运行同一组数据样本。保存测试系统、架构、通过数和失败明细。
- [ ] E2 完成一条端到端用例。Windows 备份 → 在新系统恢复 → 重新定位一个程序 → 点击或热键启动 → 改皮肤并滑动分页 → 托盘唤回 → 导出并在 Windows 恢复。另做 Linux 与 macOS 的直接往返。
- [ ] E3 生成 macOS `.app` 和分发包，核对架构、签名、公证、资源与版本号。在干净 Mac 上从 Finder 安装、首次打开、升级，并验证用户配置保留。
- [ ] E4 为首轮 Linux 目标制作 `.deb`，安装桌面入口、图标及所需依赖。在干净系统安装、启动、升级和卸载，分别记录 X11 与 Wayland 的功能支持及配置保留情况。
- [ ] E5 按实际测试结果填写发行版、桌面、架构、最低系统及功能限制。更新下载说明、迁移示例和截图，提供版本标签、源码、各平台附件与 SHA-256；下载发布附件后复核校验和。

## 复测记录

执行者可直接在下表追加记录。遇到平台差异时，写清用户会看到什么、怎样继续操作以及复测条件。

| 日期 | 任务 | 环境或版本 | 结果与证据 |
| --- | --- | --- | --- |
| 2026-12-06 | P1–P3 | Windows 源码 `452b752` | 已核对项目结构、备份协议及现有构建与测试入口，详见基线一节 |
| 2026-12-06 | B1/B2/B3/B4、E1 部分 | Windows Win32、Win64 | `scripts/Test-Release.ps1` 每架构 15 项全部通过。`scripts/Build-Release.ps1 -Version 0.1.0-portcheck.20261206` 双架构 Release 构建和本地打包通过 |
| 2026-12-06 | A2/A3 | `platforms/desktop/ICOStartDesktop.dproj` | Win64 样机能启动、退出。Linux64 和 OSXARM64 均在编译器调用处失败。三份实测日志位于 `test-output/desktop-probe/` |

## 复现与下一次验收

- [x] A4 云端贴边算法子项（2026-12-06）。GitHub Actions 分支 `ci/desktop-cloud` 提交 `c3ddda5` 使用 Free Pascal 编译并执行原工程 `EdgeAutoHideSmoke`。测试用临时源副本映射 Delphi RTL 单元名。Ubuntu 生成 x86-64 ELF，macOS 生成 arm64 Mach-O，四边检测、负坐标、唤回区域和动画断言均通过。
- [ ] A2/A3 云端 FMX 桌面构建。同次两个目标在 Windows runner 查找 `rsvars.bat` 时终止。完整桌面产物及交互验收仍待可用的 Delphi 12.3 云端环境。后续使用云端构建，本机安装步骤 A1.3 暂停。[GitHub Actions 构建记录](https://github.com/29583855/ICOStart/actions/runs/47600966812)

### GitHub 原生桌面预览包（2026-12-06）

- [x] 在 `ci/desktop-cloud` 建立独立 Lazarus/LCL 桌面入口。Ubuntu 使用 GTK2，Apple Silicon 使用 Cocoa。依赖由 GitHub runner 获取，Windows Delphi 12.3 工程继续使用原入口。
- [x] Ubuntu 24.04 amd64 已通过 `.deb` 安装、ELF 架构与动态依赖检查。窗口从已安装程序打开，Xvfb 中验证可见性、中文栏目、子项排序、上一级、路径搜索和空栏目。[首次通过的任务](https://github.com/29583855/ICOStart/actions/runs/47602503429/job/145933682075)
- [x] 验证 v2 备份。用 `fixtures/portable-profile.json` 和真实 PNG 导出、恢复并比对配置和资源。改写归档中的配置后，恢复被拒绝，原配置内容保持一致。
- [x] macOS 15 Apple Silicon 已完成 `.app` 打包。从归档解压后通过 arm64 架构检查、ad hoc 签名校验和 `open` 启动测试。Cocoa 主窗口内的同一组中文样本与备份测试通过。
- [x] 源码 `975cb6a` 在同一轮完成两端桌面构建及两端贴边算法回归，共四项通过。两个安装包已从 Actions 下载并在本机复核 SHA-256。[完整构建记录](https://github.com/29583855/ICOStart/actions/runs/47603123571)

| 文件 | SHA-256 |
| --- | --- |
| `ICOStart-macOS-arm64.zip` | `de16e5dc5b5edbb244a25012ba6f442c10195bf91ec7e1dd9620e7f924de8b0c` |
| `ICOStart-ubuntu24.04-amd64.deb` | `ea40fc5c631b46297a9976b02b2e2d2738b880f754d5af747479f8dc95e3d8f3` |

- [ ] 继续验收 Windows 现有功能在原生界面的覆盖情况，包括托盘唤回、贴边动画、全局热键、启动参数与工作目录，以及 Linux Wayland。Mac 的 Developer ID 签名、公证及干净用户首次启动待验收。

在 Ubuntu 的下载目录运行 `sudo apt install ./ICOStart-ubuntu24.04-amd64.deb`，再从应用菜单打开 ICOStart。Mac 包解压后打开 `ICOStart.app`。首次启动显示“常用”栏目，点击“添加”可加入文件；点击“导入”可选择 `profile.json` 或 `.icostart-backup`。迁移 Windows 启动目标时，选中项目并点击“重新定位”指定本机文件。旧 `.vbk6` 使用 Windows 版先转存为 `.icostart-backup`。

### Delphi FMX 样机复现

在仓库根目录的 PowerShell 中运行以下命令。FMX 路线需先配置目标编译器、SDK 和 FMXLinux。

```powershell
.\scripts\Test-Release.ps1
.\scripts\Build-DesktopProbe.ps1 -Platform Win64
.\scripts\Build-DesktopProbe.ps1 -Platform OSXARM64
.\scripts\Build-DesktopProbe.ps1 -Platform Linux64
```

Win64 桌面样机位于 `build/desktop-probe/Win64/Release/ICOStartDesktop.exe`。运行后可选择「恢复备份」，选择栏目，按名称或路径搜索，选中文件后使用「重新定位」，再用「导出备份」做往返。恢复会替换样机当前配置。`.vbk6` 的过渡流程为在 Windows ICOStart 中先导出当前面板，恢复 VStart6 备份，再将恢复的面板导出为 `.icostart-backup`。

## TODO 与简化实现审查 · 2026-12-06

- [x] 扫描 `src`、`platforms`、`tests` 与 `scripts`。对已有中文源码按 UTF-8 与 GBK 分别核对，未发现显式 `TODO`、`FIXME` 或 `stub` 标记。文件夹导航条“占位”指其绘制区域，与未实现功能无关。
- [x] 按实际执行入口复核。`Services.VStart6.ReadStorage` 使用 Windows 结构化存储及 MSXML，遇到独立热键、受保护栏目、嵌套或带热键启动项会拒绝导入。B5 的目标平台直接读取器待实现。
- [x] 核对 `ShowScheduleManager`。Windows 当前通过 `schtasks /SC ONCE` 创建一次性系统操作。D4 的启停、重复、睡眠补执行和跨平台后台执行仍待实现和验证。
- [x] 核对桌面样机。已接入真实配置、栏目筛选、搜索、备份和文件绑定。面板文件夹按已有排序显示直接子项，双击进入，“上一级”返回，输入关键词搜索整个栏目。图标网格、分页、完整编辑和启动分派仍需开发。关闭按钮会退出样机，托盘唤回、边缘动画和全局热键属于后续 C/D 工作。
- [x] 原生桌面入口已在 Apple Silicon 与 Ubuntu 两端运行同一份样本，窗口交互和备份结果见上方 GitHub 记录。
- [ ] 按 C/D 继续完善桌面启动器交互和系统集成。

工具链与桌面接口的查阅入口为 Embarcadero RAD Studio 12 Athens 的 *Supported Target Platforms*、FMXLinux 的版本与部署说明、XDG Desktop Portal 的 *GlobalShortcuts* 和 Apple Developer 的 *Notarizing macOS software before distribution*。A 阶段将采用的具体版本和实机结果记入上表。
