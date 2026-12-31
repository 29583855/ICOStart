# ICOStart

ICOStart 是使用 Delphi 12.3 VCL 开发的 Windows 桌面启动器，提供自绘界面、栏目与图标管理、搜索、热键、计划任务、换肤、透明度、托盘和贴边隐藏动画。

[下载 Windows 版本](https://github.com/29583855/ICOStart/releases) · [开发计划](ICOStart_功能开发计划.md) · [问题反馈](https://github.com/29583855/ICOStart/issues)

## 下载与使用

当前预览版为 `v0.1.0-preview.20261218.4`。请按 Windows 架构选择运行包。

- `ICOStart-0.1.0-preview.20261218.4-windows-x64.zip` 适用于 64 位 Windows。
- `ICOStart-0.1.0-preview.20261218.4-windows-x86.zip` 可用于 32 位或 64 位 Windows。
- `SHA256SUMS.txt`：压缩包的 SHA-256 校验值。

解压完整压缩包，保留 `ICOStart.exe` 与 `resources` 目录的相对位置，然后运行 `ICOStart.exe`。程序关闭主窗口后会留在托盘；托盘菜单可以退出。更新前先从托盘退出旧进程，再解压新版本。

当前构建和自动回归验证在 Windows 本机完成，未完成所有 Windows 版本和多显示器组合验证。

## 功能与开发状态

- 自绘标题栏、圆角、透明度、背景图片、皮肤选择与工具提示。
- 栏目滚动、栏目右键管理、图标选择和拖动排序。在多页栏目中按住空白处横向拖动即可翻页，页点会随页面移动。
- 右键单个文件、程序或磁盘文件夹，选择「打开所在文件夹」，在资源管理器中选中目标。
- 搜索与启动、程序和文件夹导入、热键与计划任务配置。
- 托盘驻留、再次启动唤出、贴边隐藏和显示动画。拖动标题栏时窗口跟随鼠标，松手时才吸附；从边缘向内拖开超过 2 个逻辑像素即可脱离。
- ICOStart 自身配置与备份，以及正在持续完善的 VStart6 功能对照迁移。

VStart5/6 原生数据的完整 Reader/Writer、密码保护与加密，以及完整任务生命周期等条目仍以开发计划中的未勾选项为准；本版本不宣称已经完整兼容 VStart6 的所有功能及备份格式。

2026-12-06 构建新增 VStart6 `.vbk6` 导入。在「设置 → 其他 → 恢复」选择原备份，可迁移普通栏目、启动项、参数、工作目录、备份内引用的 `.lnk` 以及部分窗口设置。原有磁盘路径会保留。恢复将替换当前面板，请先备份当前配置。带密码、嵌套项目或独立热键的备份会提示暂不支持。导出格式仍为 `.icostart-backup`。

## 从源码编译

需要 Windows、已授权安装的 Delphi 12.3 / RAD Studio 23.0（含 Win32、Win64 编译器）、MSBuild 和 PowerShell。默认工具目录为 `C:\Program Files (x86)\Embarcadero\Studio\23.0`。

```powershell
# 编译两个架构并制作可独立解压运行的 Release 包
.\scripts\Build-Release.ps1 -Version 0.1.0-preview.20261218.4

# 对两个架构分别执行 16 项相关回归测试
.\scripts\Test-Release.ps1
```

工具安装位置不同可使用两个脚本的 `-BdsRoot` 参数。Release 可执行文件生成于 `Win64\Release`、`Win32\Release`。ZIP 包和校验文件位于 `dist\0.1.0-preview.20261218.4`，构建与测试记录位于 `test-output`。

也可以在 Delphi IDE 中打开 `ICOStart.dproj`，选择 `Release` 与 `Win64` 或 `Win32` 后编译。脚本构建不需要 VStart6 本机目录。

## 文件与编码

`src` 为业务与界面源码，`resources` 为运行资源，`tests` 为测试，`docs` 为对照计划和修改记录。GitHub 仓库不包含本机用户配置、历史备份、参考软件副本或临时输出。

现有源文件包含 GBK/CP936 与带 BOM 的 UTF-8；请保留各文件原编码与换行。`.gitattributes` 禁止 Git 自动转换换行。新发布说明与本 README 使用 UTF-8。

第三方图标的原始许可证及来源说明见 [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md)。
