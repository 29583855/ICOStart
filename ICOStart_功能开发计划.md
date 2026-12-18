ICOStart 功能开发计划（VStart6 迁移）

更新时间：2026-11-14

## VStart6 按钮与菜单功能专项对照

详细计划见 [VStart6 按钮、菜单及后续功能对照修改计划](docs/VStart6_按钮菜单功能对照修改计划.md)。本次先交付计划，不修改业务代码。

- [x] 完成首轮参考文件/程序集控件线索与本项目源码审查，登记21项具体差异、18条主入口链及59项系统功能目录。
- [x] 将按钮、菜单、后续对话框、最终操作及持久化结果分开规划，每项保留 `[ ]` 验收进度。
- [ ] 补齐隔离参考程序运行取证；本轮尚未取得可定位窗口，静态线索不作为点击结果的实测证据。
- [ ] 按专项计划阶段A～J依次补证、实施、验收和勾选，并同步修改记录。

本总计划既有 `[x]` 记录历史基础实现；“密码保护仅切换IsLocked、皮肤在线按钮打开本地文件框、运行方式未传入启动API、休眠映射睡眠、部分设置不持久化”等问题，以专项对照计划的差异及验收状态为准，不视为已完成参考功能兼容。

## 进度规则

- `[ ]` 未开始或尚未满足验收条件。
- `[-]` 正在执行；同一时间只允许一项处于此状态。
- `[x]` 已实现且有构建、测试或运行证据。
- `[!]` 被外部证据或权限阻断；不得以猜测实现替代。

## 2026-11-14：按钮美化专项

- [x] 核对 GitHub 开源图标及许可，选用 Lucide 的固定提交版本，保存所用 SVG 原稿和完整 ISC/MIT 许可。证据：`resources\Icons\Lucide\LICENSE` 与同目录 `README.md`。
- [x] 新增 `App.UiButtons`，以原生 VCL 按钮承载输入、以 GDI+ 抗锯齿绘制圆角、细边框及统一图标，避免新增运行时 SVG 依赖。
- [x] 统一普通、主操作、悬停、按下、禁用及焦点状态；背景根据父控件明暗调整，主面板命令跟随皮肤前景色。
- [x] 热键编辑工具栏改为发送文本、文件、文件夹、系统功能四个图标按钮，保留中文功能提示及可访问名称；关闭入口改用矢量图标。
- [x] 热键管理、文本发送、系统功能、计划任务、项目编辑、设置和皮肤面板按钮接入统一外观；保留标题拖动事件和原有功能处理入口。
- [x] 修复热键编辑空白字段显示控件名称的问题，文本编辑框同样按先命名后赋值的顺序初始化。
- [x] 使用 Delphi 12.3 分别完整编译 Win64 和 Win32，并为输出目录配齐皮肤及许可资源。证据：`build\button-polish-20261114\Win64\ICOStart.exe`、`build\button-polish-20261114\Win32\ICOStart.exe`。
- [x] 完成隔离预览中的主面板、热键管理、热键编辑按钮外观核对，中文、图标和空白字段显示正常。证据：`test-output\button-polish-20261114\hotkey-editor.png`。
- [x] 验证新增/文本入口、控制键插入、取消返回、Tab 焦点切换及 Esc 取消；修复多行文本框接管 Esc 和长控制键名称被截断的问题。证据：`test-output\button-polish-20261114\text-buttons.png`。
- [x] 补充本次修改记录、第三方资源出处和验证范围；未完成的全项目迁移任务继续保留原状态。

## 已完成基础

- [x] Delphi 12.3 VCL Win64/Win32 工程、DPI manifest、目录结构和 VStart6 fixture 清单。
- [x] JSON profile、原子保存、损坏 profile 备份回退、schema 高版本拒绝和恢复点保留 20 份。
- [x] 原生 `.icostart-backup` ZIP 备份/恢复、SHA-256、白名单和损坏 ZIP 防护。
- [x] 自绘无边框窗口、透明度、标题命令区、分类 Tab、三列图标网格、分页圆点、搜索和底部命令区。
  - [x] 分类条左右滚动箭头、固定末尾“+”入口、超出可视区的栏目切换，以及栏目右键菜单（改标题、换图标、显示模式、锁定、删除）。证据：`App.MainForm`，Win64/Win32 构建通过。
  - [x] 皮肤弹出面板：校园、蓝天、日蚀、木纹和内置色彩缩略图；显式 PNG/JPEG/BMP 解码、安装/调试资源路径兼容、即时应用与 profile 持久化。证据：`D:\codex\theme-panel-final.png`、隔离 profile `themeId=eclipse`、Win64/Win32 构建通过。
- [x] 系统非客户区移除，`WM_NCHITTEST` 支持拖动和四边/四角缩放。
- [x] 托盘、贴边隐藏、全局显示热键和 Win64 单实例 `WM_COPYDATA` 命令转发。
- [x] EXE/目录/LNK/URL 拖放；LNK 解析目标、参数、工作目录与图标位置。
- [x] VStart6 蓝天、日蚀、校园、木纹主题资源，以及经典绿、浅色、深色内置主题。
- [x] 日志、错误编号、日志 smoke test、profile/恢复点/路径/快捷方式 smoke tests。

## 阶段 0：VStart6 行为取证

- [ ] 编制 `docs\VStart6_行为矩阵.md`，为 `CORE-*` 记录操作、结果和截图。
- [ ] 记录 `WIN-*`：拖动、置顶、启动隐藏、运行隐藏、位置记忆。
- [ ] 记录 `WIN-07`：左/右/上/下贴边隐藏与鼠标唤出。
- [ ] 记录 `TRAY-*`、`START-*`、`HOT-*` 的参考程序实际行为。
- [ ] 记录 `SYS-*` 系统链接/动作的命令、权限与提示。
- [ ] 为功能矩阵补充 ICOStart 模块、测试编号、证据路径、状态列。
- [ ] 阶段验收：所有迁移编号均可追溯。

## 阶段 1：数据、安全与诊断

- [x] 日志目录、UTC 行格式、等级和错误编号：`Infrastructure.Logging`。
- [x] 保存前恢复点与最多 20 份清理：`RestorePointSmoke`。
- [x] 配置损坏回退与 `PROFILE-LOAD-001` 日志。
- [x] 不支持 schema 拒绝与 `PROFILE-VERSION-001`。
- [x] 保存失败可读错误 `PROFILE-SAVE-001`。
- [ ] 磁盘满和权限拒绝的环境注入测试。
  - [x] 已覆盖可控拒绝写入：`ProfileStoreSmoke` 以临时文件作为父路径注入失败，并验证 `PROFILE-SAVE-001`。
  - [ ] 真实磁盘满需文件系统配额/虚拟磁盘实机环境，当前不伪造。
- [x] 根目录规范化、相对/绝对转换、绝对路径注入与 `..` 逃逸拒绝：`Infrastructure.Paths`。
- [ ] 将 `baseId`、`pathMode` 接入 profile schema 和导入映射。
  - [x] 已接入 ICOStart profile schema 的项目与根目录表，旧 profile 默认绝对路径。证据：`DomainSmoke` 验证 JSON 往返。
  - [ ] VStart 导入映射待 Reader 差分证据完成。
- [x] 补充根目录移动、缺失根目录和长路径集成测试。证据：扩展 `PathsSmoke` 在临时路径验证重定位后相对路径重基、缺失根规范化及长路径往返。
- [x] 封装 Windows CNG：AES-256-GCM 与 PBKDF2-HMAC-SHA-256。证据：`src\Infrastructure\Infrastructure.CngCrypto.pas` 使用 Windows BCrypt/CNG，随机盐和 nonce，AES-GCM 认证标签，PBKDF2 迭代次数固定为 200000。
- [x] 加密/解密、盐、nonce、认证标签和失败向量测试。证据：`tests\CngCryptoSmoke.dpr` 验证 PBKDF2-SHA256 标准向量、AES-GCM 往返、错误密码、标签篡改、截断包和零迭代拒绝；Win64/Win32 `PASS`。
- [x] 脱敏日志滚动、诊断包导出。证据：最近 14 天滚动、用户目录脱敏、仅日志/环境摘要 ZIP；`LoggingSmoke` 验证通过。
- [x] Win64 数据层 smoke tests：日志、profile、恢复点、路径、快捷方式。
- [x] Win32 数据层 smoke tests。证据：Domain、ProfileStore、RestorePoint、Paths、Logging、Shortcuts 全部编译运行通过。
- [x] 原生备份导出 -> 清空隔离 profile -> 导入 -> 语义比较回归。证据：`BackupSmoke` 使用临时 profile 验证主题、设置、项目、路径根目录和相对路径语义恢复。

## 阶段 2：启动面板与项目操作

- [x] 自绘无边框标题、设置/皮肤/关闭命令、Tab、图标网格、分页点、搜索和底栏。
  - [x] 右上角深色设置菜单：检查更新、建议提交、访问主页、关于、退出；底栏深色“添加、热键、计划、电源”菜单与上方展开定位。证据：`App.MainForm`、`D:\codex\settings-menu-custom.png`、`D:\codex\add-menu-custom.png`、`D:\codex\power-menu-custom.png`。
  - [x] 添加菜单可导入文件/快捷方式、创建网址和系统功能项目、创建 Documents 文件夹；系统功能项目启动时要求确认。
  - [x] 热键管理窗口显示并配置全局显示热键；计划任务窗口可创建 Windows `schtasks /SC ONCE` 一次性锁定、注销、休眠、重启或关机任务。证据：`D:\codex\hotkey-manager-custom.png`、`D:\codex\schedule-manager-custom.png`。
- [x] 最小尺寸、四边/四角调整、窗口拖动和自绘响应式布局。
- [x] Tab 当前态、鼠标切换和分页重置。
- [x] 超出宽度的分类 Tab 左右滚动、固定末尾“+”和栏目右键菜单。证据：`FCategoryOffset`、`CategoryPreviousRect`、`CategoryNextRect`、`CategoryAddRect`、`FCategoryMenu`；Win64/Win32 构建通过。
  - [x] 分类未溢出时隐藏左右箭头；溢出时才启用点击滚动。搜索框按主题着色，分页点移至分类栏下方且仅多页时显示，避免底栏滚动/白色叠层。证据：`CategoryOverflow`、`PageDotRect`、`FormResize`；Win64/Win32 构建通过。
- [x] 每页 9 项三列网格、鼠标点击分页点、左右键翻页。
- [x] 多页数据的手工交互截图证据。证据：`test-output\\ui-reference-sky-crop.png` 验证按 VStart6 参考图重绘的半透明天空面板、双层顶部栏、四列图标阵列、分页点、搜索和底栏命令区；录屏仍可在发布验收补充。
- [x] 搜索 150 ms 去抖、实时结果与 Esc 清空。
- [x] 新增项目、编辑名称/目标、文件夹/网址类型识别。
- [x] 编辑参数、工作目录、图标、运行模式与网格位置的表单。证据：右键项目菜单打开 `EditLaunchItemDialog`，`SortOrder` 作为位置保存；`DomainSmoke` 验证 `runMode` JSON 往返，Win64/Win32 构建通过。
- [x] 重命名、删除确认、F2/Delete、Enter、Ctrl+F、Esc、上下/左右选择基础。
- [x] Ctrl/Shift 多选、Ctrl+A、框选和选择状态同步。证据：`FSelectedItems` 统一选择模型、范围选择、框选渲染，Win64/Win32 构建通过。
- [x] 复制、剪切、粘贴、撤销和多选组合文件夹。证据：内部 JSON 剪贴板、切贴与单步 profile 快照撤销；批量文件夹仍复用现有文件夹模型，Win64/Win32 构建通过。
- [x] 外部 EXE、目录、LNK、URL 拖入与当前分类导入。
- [x] 网格重排和跨分类移动。证据：设置菜单中的分类移动、上移/下移，profile `SortOrder` 持久化，Win64/Win32 构建通过。
- [x] Shell 启动基础与错误提示。
- [x] `.lnk`/`.url` 解析：`ShortcutsSmoke`。
- [x] EXE/LNK/关联图标提取、缓存和默认图标回退。证据：`SHGetFileInfo`、按来源/DPI 的拥有型图标缓存与字符回退，Win64/Win32 构建通过。
- [x] 200 项交互与 1000 项搜索性能夹具、性能记录。证据：`PerformanceSmoke` 内存 fixture 创建 1000 项、重复搜索；Win64 记录 1 ms（门槛 2 s）。
- [ ] EXE/LNK/目录/URL/无效路径/无权限路径完整回归。

## 阶段 3：皮肤、窗口与系统入口

- [x] 主题 token：背景、文字、玻璃、选择、图标格、透明度、圆角。
- [x] `blue-sky`、`eclipse`、`school`、`wood`、`green-classic`、`light-clean`、`dark-glass` 主题。
- [x] 自定义背景、填充/适应/平铺、蒙层颜色与独立 Alpha。证据：设置菜单配置、JSON 往返 `DomainSmoke`、Win64/Win32 构建通过；自绘覆盖层按 alpha 合成。
- [ ] 主题即时预览、取消、保存、资源复制和高对比度回退。
  - [x] 已完成皮肤缩略图面板的即时切换、保存和内置资源加载；`themeId=eclipse` 隔离运行验证通过。取消、资源复制和高对比度回退仍按上级未完成项跟踪。
- [x] `WM_DPICHANGED` 建议矩形与自绘布局重算。
- [ ] 按 DPI 的图标尺寸、字体、间距和缓存失效。
  - [x] `WM_DPICHANGED` 使用建议矩形并重算搜索/自绘布局。证据：`WMDpiChanged`，Win64 构建启动通过。
  - [x] 将图标、字体和间距按当前 DPI 缩放并实现图标缓存失效。证据：`Scaled`、`WM_DPICHANGED` 缓存清理，Win64/Win32 构建通过。
- [ ] 100/125/150/200% DPI、单/双屏与任务栏位置手工矩阵。
- [x] 置顶、贴边隐藏、位置保存、启动隐藏、运行成功后隐藏基础。
- [ ] 显示器/任务栏/睡眠/RDP 位置纠正。
- [x] 命名 mutex、首实例检测和 `WM_COPYDATA` 转发。
- [x] `--show`、`--tray`、`--settings`；首实例接收转发命令。
- [ ] `--import` 在导入向导完成后启用。
- [x] 开始菜单快捷方式与“已运行实例唤出”。证据：设置菜单创建 `%APPDATA%` 开始菜单快捷方式；`ShortcutsSmoke` 临时目录创建/解析往返通过，现有 mutex/`WM_COPYDATA` 接收 `--show`。
- [x] 当前用户 Run 开机启动检测、启用、禁用、修复。证据：`Infrastructure.Startup` 仅管理 ICOStart 当前用户值；`StartupSmoke` 在测试专用 HKCU 键验证启用/禁用/修复，Win64 构建通过。

## 阶段 4：热键、系统工具与加密文件夹

- [x] 默认 Ctrl+Alt+Space 显示面板热键与冲突提示。
- [x] 热键模型、录入控件、启用/禁用/修改/释放。证据：profile 持久化组合键、设置菜单修改/0 禁用、冲突后自动释放；`DomainSmoke`、Win64/Win32 构建通过。
- [x] 项目启动热键的编辑与持久化：热键管理支持添加、编辑、解除；“编辑快捷方式”窗口提供标题、链接、图标、参数、起始目录、组合键直接录入、运行方式、备注和图标预览。每个项目使用独立 Windows 热键 ID，按下后经既有启动管线运行；冲突保留配置并提示。证据：`App.MainForm.pas`、`Domain.Model.pas`、`DomainSmoke`、Win64/Win32 构建通过。
- [x] 热键编辑窗口补齐 VStart6 操作入口：右上角关闭、组合键依赖的“选择运行”复选框及中文提示；标题下方“发送文本、选择文件、选择文件夹、选择系统功能”按钮。文本编辑支持 Enter、Tab、方向、删除等控制键标记并在热键触发时发送到前台窗口；系统功能按系统链接、系统操作、特殊功能、控制面板四类选择。证据：`App.MainForm.pas`、`Domain.Model.pas`、`DomainSmoke` PASS、Win64/Win32 构建通过。
- [ ] 项目启动和 Unicode 文本发送热键；中文/IME 测试。
- [x] 解析 `SysLink.zh-cn.vs`，建立受限系统链接目录与白名单。证据：`Infrastructure.SystemLinks` 只读解析器及 `SystemLinksSmoke`；安全链接与需确认动作分级。
- [x] Windows 10/11 `ms-settings:` 映射与低风险系统链接。证据：`Infrastructure.SystemLinks.TryMapModernSettings` 仅映射 CPL 设置入口；`SystemLinksSmoke` 验证电源映射且拒绝映射 `#ShutDown`。
- [ ] 关机、重启、注销、锁屏、睡眠、休眠、显示器能力探测。
  - [x] 已完成非执行安全策略：`Infrastructure.SystemActions` 对全部动作要求确认并提供审计编号；`SystemActionsSmoke` 通过。睡眠/休眠在未验证平台绑定时明确不可用。
  - [x] 已接入带二次确认的 Windows 锁定、注销、休眠、重启、关机调用，并记录 `SYSTEM-ACTION-001` 审计事件；`SystemActionsSmoke` Win64 `PASS`。睡眠能力通过 `SetSystemPowerState` 调用；休眠和显示器能力探测仍未完成。
- [ ] 高风险动作二次确认、30 秒倒计时和取消。
- [ ] 系统动作审计日志、权限失败报告。
- [ ] CNG 加密文件夹、密码、会话密钥、自动锁定、脱敏显示和认证失败处理。
- [ ] 热键/系统动作/加密文件夹完整安全回归。

## 阶段 5：VStart6 / VStart5 导入

- [x] 12 个 `.vbk6` fixture 固化、SHA-256 与 OLE 容器调查。
- [-] 在隔离 VStart6 副本创建最小实验基线；欢迎界面完成后需导出基线。
- [ ] 单字段分类差分备份。
- [ ] 单字段项目差分备份。
- [ ] 图标、背景、位置、热键、设置差分备份。
- [ ] 确定 OLE 流、编码、长度、序列化顺序与版本差异。
- [ ] 只读 OLE Reader、版本识别、边界校验和字段解码。
- [ ] `InitConfig.vs` 全字段映射与相对 `App` 路径处理。
- [ ] 导入预览、冲突统计、未映射/危险动作/无效路径报告。
- [ ] 新 profile、合并、恢复点导入向导；导入后默认禁用热键/启动项/系统动作。
- [ ] 12 fixture 解析回归与 VStart6 抽样字段人工核对。
- [ ] VStart5 样本、版本识别、Reader 和不支持报告。

## 阶段 6：VStart6 写入与回导

- [!] VStart6 Writer 被差分证据阻断：未确定 OLE 流、序列化、校验/加密和可回导结构，禁止生成伪 `.vbk6`。
- [ ] 在阶段 5 差分与 Reader 验收后，设计字段降级表和 Writer。
- [ ] OLE 临时容器、流写入、校验、原子输出、预览和降级报告。
- [ ] 至少三份样本解析 -> 等价重写 -> VStart6 恢复。
- [ ] ICOStart -> `.vbk6` -> VStart6 恢复、复杂 profile 回导和人工字段核对。

## 阶段 7：发布

- [ ] Win64/Win32 全部单元、集成、格式和 UI 回归。
- [ ] 长驻、内存/GDI/句柄、性能和安全测试。
- [ ] 安装、升级、卸载、开始菜单、开机启动与干净 Win10/Win11 验收。
- [ ] 用户手册、VStart 导入说明、加密说明、已知限制和发布说明。
- [ ] 发布审查：P0/P1 为零，VStart 支持级别有证据。

- [x] 背景图主题采用独立控件色板，所有自绘按钮、边框、搜索框和分页点随皮肤同步；顶部与底部命令以细线矢量图标替换字符图标。证据：src\App\App.MainForm.pas 的 SelectThemeTokens 与 LaunchSurfacePaint。

- [x] 搜索框和标题文字改为透明画布绘制，窗体使用轻微圆角区域；为顶部、栏目导航、搜索与底部命令补齐中文悬停功能提示。证据：src\App\App.MainForm.pas 的 ApplyRoundedWindowRegion、HintForPart 与 LaunchSurfacePaint。

- [x] 统一管理皮肤面板与命令菜单等临时浮层：点击主界面空白处立即隐藏，皮肤按钮再次点击可关闭面板，切换浮层时自动关闭另一个。证据：DismissTransientPanels、ShowCommandPopup、ShowThemeMenu。

- [x] 主窗体支持 400x360 起的边框缩放；启动项目区按可用宽高动态计算 3-8 列、2-8 行及每页容量，搜索、命令、栏目和页码随尺寸重排，缩小时自动校正当前页。证据：GridColumnCount、GridRowCount、ItemsPerPage、FormResize。

- [x] 分页点移动至底部搜索栏上方的独立轨道；当前页使用更大的实心描边点突出显示，内容空白区可左键水平拖动切换前后页并同步更新选中点。证据：PageDotRect、LaunchSurfacePaint、LaunchSurfaceMouseMove。

- [x] 修复此电脑等 Shell 链接被误判为系统动作的问题；支持单击或双击运行、图标悬停描边高亮，并新增基本和其他设置页面。证据：LaunchItem、DrawLaunchTile、ShowSettingsDialog。
- [x] 拖动或缩放结束后检测工作区边缘；已贴边且启用自动隐藏时，350ms 后自动缩进，仅保留边缘唤出条。证据：WMExitSizeMove 与 HideTimerTimer。
- [x] 四边与四角使用 DPI 缩放的无边框调整大小命中区；贴边缩进后以 80ms 鼠标监测识别原边缘带并自动展开；托盘图标显式继承应用图标并保持可见。证据：WMNCHitTest、EdgeRevealTimerTimer、FTrayIcon.Icon。
- [x] 主画布离开后重新启动贴边隐藏计时器；关闭和 Alt+F4 隐藏到托盘并从任务栏移除，只有托盘或设置菜单的退出命令才结束程序。证据：LaunchSurfaceMouseLeave、DoClose、ShowInTaskbar。
- [x] 创建多尺寸 S 应用图标并编译到 ICOStart.res；主窗体和托盘共用应用图标，应用不再创建任务栏主窗体按钮。证据：resources\ICOStart.ico、ICOStart.rc、ICOStart.dpr。
- [x] 主画布悬停时提前判定 DPI 缩放后的四边和四角调整区，自动显示对应的水平、垂直或对角缩放鼠标指针。证据：ResizeCursorAt 与 LaunchSurfaceMouseMove。
- [x] 底部搜索框固定为 150 DPI 缩放像素宽度，不再随窗口宽度拉伸，右侧命令保持贴右布局。证据：SearchBoxRect。
- [x] 启动项目支持按住拖动排序：超过拖动阈值时显示目标格高亮，松开后将项目插入目标位置、重写分类 SortOrder 并保存；单击运行模式在未拖动时才启动。证据：CommitItemDrag、LaunchSurfaceMouseMove、LaunchSurfaceMouseUp。

## 2026-11-14 功能对照实施同步

- [x] 按 `docs\VStart6_按钮菜单功能对照修改计划.md` 进入实施，完成运行方式、电源动作区分、皮肤持久化、共用系统目录和原生资源备份等已验收子项。
- [x] 完成Win64/Win32构建及各9组回归测试；原始文件编码保持不变，VStart6原目录关键文件摘要未改变。
- [x] 更新 `docs\修改记录_2026-11-14_功能对照实施.md`，列出代码、测试、EXE位置及尚未完成范围。
- [ ] 完成对照计划其余未勾选项。原有历史[x]不作为完全兼容依据；参考动态取证、全部59项执行、真实密码保护、计划任务管理、VStart5/6读写及完整UI对齐仍未全部完成。

### 继续实施：内部文件夹、批量操作和搜索输入

- [x] 面板文件夹与磁盘目录分开处理，父链校验同栏目、虚拟父级和无循环；界面进入/返回/关闭、完整路径及当前位置递归搜索。
- [x] 新建/多选组合面板文件夹、完整子树移动和复制、多选整体排序、批量删除记录、拖入和拖出；复制重建ID和相对路径根，不重复启用热键。
- [x] 剪切不立即删记录，粘贴成功后才移动；失败/未粘贴保留源数据。删除/撤销/恢复重建热键与图标，避免失效引用。
- [x] 搜索使用真实宽度的原生透明EDIT；当前机器验证中文输入、候选空格确认、Ctrl+A替换、长文本水平滚动及图片背景连续性。编码保持CP936，新增函数添加日期和中文说明。
- [x] Win64/Win32正式构建及各10组测试通过；新增ItemTreeSmoke覆盖树操作、错误回滚、路径根和原生ZIP恢复重载。
- [ ] 搜索Enter/Esc与全部输入法的最终回归、文件夹参考精确外观/内联命名、跨页/栏目悬停、DPI/多屏，以及对照计划其余功能；逐项验收后再勾选。

### 2026-11-14 追加：按钮大小和贴边动画

- [x] 右上角及右下角命令按钮从20增至26逻辑像素，图标与点击范围同步放大；搜索框固定150逻辑像素。
- [x] 四边靠近后延迟自动滑入，鼠标回到原边缘位置平滑滑出，离开后再次收起；保留透明背景及边缘细条。
- [x] 修复子控件离开不触发、取消动画旧消息、托盘显示后再隐藏以及屏幕外坐标持久化；拖动、缩放和菜单操作暂停收起。
- [x] 双架构编译及EdgeAutoHideSmoke通过，原有各10组回归通过；独立预览保留实际动画边界证据。
- [x] 更新按钮菜单对照计划及《修改记录_2026-11-14_按钮放大与贴边动画》，同步主目录与Debug目录EXE，备份旧版本。

### 2026-11-14 追加：栏目标题右键菜单完善

- [x] 按截图实现修改标题、选择图标、仅标题、仅图标、标题和图标、禁止修改、删除七项及对应助记键/分隔/勾选状态；命令枚举与栏目ID保证右键目标正确。
- [x] 标题校验首尾空白、空名、换行和长度；Unicode及&正确显示，允许重名；三种模式实际参与绘制并持久化，保留当前栏目宽度。
- [x] 图标选择改为真实窗口：八种内置图标、ICO/PNG/BMP/JPEG、EXE/DLL/ICL图标提取、选择预览、确定/取消及标题拖动关闭。确认后复制到配置资源目录并去重，原生备份包含图标。
- [x] 锁定后禁止改名、改图标、切换显示及删除，允许解除；明确这是非密码编辑锁。删除说明记录范围、默认取消、保留最后一栏、修正当前栏目和分页并支持立即撤销；不删除磁盘目标。
- [x] 双架构编译及各13组测试通过；隔离界面验证模式、图标、中文标题、锁状态及重启保留；新增测试覆盖图片导入去重、坏图拒绝、ICO绘制边界、栏目删除/备份/重载。
- [x] 更新 `docs\修改记录_2026-11-14_栏目右键菜单.md`、对照计划及原实施记录；保留原编码，备份旧EXE并同步主目录/Debug目录。
- [ ] 参考栏目可变宽度策略、最后一栏精确行为、混合DPI/多屏及完整删除交互矩阵继续专项核验。真正密码保护、VStart5/6读写及其余未勾选项保持未完成，不能据本次菜单完成宣称全部移植完成。

## 2026-12-18 栏目箭头误启动修复

- [x] 旧版隔离测试在选中项目后连点右箭头，错误触发一次启动请求。自绘画布不再通过无坐标的双击事件启动选中项，改用按下位置判断；单击模式还要求释放时命中原项目。左右箭头连续按下只滚动栏目，保留选择。
- [x] Win32、Win64 Release 编译通过。隔离测试用计数器替代实际启动，验证无选择和已有选择时的左右滚动、项目单击和双击、回车、跨项目及中断按下；未打开用户文件。失败记录和两架构通过记录见本机 `build\arrow-probe-20261218` 下的 `before-Win64`、`fixed-Win32`、`fixed-Win64` 各目录 `result.txt`。

## 2026-12-18 项目右键定位（Windows）

- [x] 单选文件、程序或磁盘目录时，可从“重命名”下方的“打开所在文件夹”定位目标；锁定栏目可用，多选、网址、系统项、文本及面板文件夹不可用。目标失效时提示，不启动项目。
- [x] 隔离源码构建 Win64、Win32 Release，各 13 组回归通过，`FunctionalSmoke` 覆盖中文、空格、逗号、环境变量、映射路径与失效目标。菜单探针验证两种架构的启用状态及传给 Shell 的文件和目录标识，不代替真实资源管理器窗口的手工验收。两个 ZIP 的架构、资源和 SHA-256 已核对。
