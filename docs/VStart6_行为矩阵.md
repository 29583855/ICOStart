# VStart6 行为矩阵

| 编号 | 观察状态 | 证据/来源 | ICOStart 测试 |
| --- | --- | --- | --- |
| CORE-01 | 已从截图确认主面板布局，待运行时逐项核验 | 用户截图 | UI-CORE-01 |
| WIN-07 | 已确认“贴边缩进、鼠标靠近恢复”的需求，待四边录屏 | 用户需求 | UI-WIN-07 |
| DATA-03 | 已确认 `.vbk6` 是 OLE Compound File，待流目录分析 | 20260812.vbk6 头部 | FORMAT-01 |
| DATA-07 | 已提取 InitConfig 字段，待保存时机/语义实验 | Files\\InitConfig.vs | FORMAT-02 |
| SYS-01 | 已解析系统链接资源；Explorer/CPL 归为安全链接，关机/清理/结束进程等归为需确认动作，待逐项运行验证 | Files\\SysLink.zh-cn.vs；SystemLinksSmoke | SYS-01 |

未完成条目必须在此文档补充操作步骤、截图、系统版本和最终结论后，才能更新主计划的对应验收项。

## 2026-11-14 本项目整改验证

以下记录验证ICOStart实现，不代表本轮已取得VStart6运行行为证据。

| 编号 | 验证结果 | 证据 |
| --- | --- | --- |
| FIX-LAUNCH | 三种运行方式、环境变量、相对路径根及越界拒绝通过 | FunctionalSmoke；Win64/Win32-regression.txt |
| FIX-POWER | 睡眠/休眠分离，显示器动作有执行分支；未确认执行被拒绝 | FunctionalSmoke、power-catalog.png；未实际执行电源操作 |
| FIX-SKIN | 模式、颜色、图片及双Alpha往返、边界、重启保持；浏览与未配置在线入口区分 | FunctionalSmoke、skin-panel.png；隔离预览配置 |
| FIX-SYSTEM | 59条/四组/唯一ID通过；文件夹选项、键盘入口已校正；普通/热键共用选择窗 | FunctionalSmoke、system-links.png |
| FIX-EDIT | 普通项目共用快捷方式编辑器，热键可空；改标题后取消，profile字节保持不变 | shared-editor.png；regression.txt |
| FIX-BACKUP | 资源可移植、去重、篡改拒绝、模型验证、保存失败回滚及v1兼容通过 | BackupAssetsSmoke；Win64/Win32-regression.txt |
| FIX-TREE | 面板/磁盘目录区别、同栏目父链、完整子树移动/复制/删除、多选排序和路径根冲突通过 | 双架构ItemTreeSmoke；包含真实ZIP导出/恢复/重载 |
| UI-TREE | 独立配置实测进入、Backspace返回、嵌套路径、关闭至根、拖入/拖出、多选菜单和组合命名 | item-tree-folder.png、item-tree-nested.png、item-tree-multiselect.png |
| FIX-CUT | 剪切后保留源记录，粘贴后按原ID移动，未粘贴不删除 | 隔离preview-data；实现核查CopySelectionToClipboard/PasteFromClipboard |
| UI-SEARCH | 原生透明EDIT显示中文、Ctrl+A替换、长文本滚动/Home，图片背景连续；已观察实际中文候选及空格确认 | search-native-long.png、search-native-picture-text.png、search-ime-candidate.png |
| UI-SEARCH-KEY | 已补IMM查询及搜索对话键路由；最终候选Enter/搜索Enter交互仍证据不足，保持待验收 | 对照计划EXEC-22，不能标记完整IME通过 |

参考隔离副本在CLR4兼容配置下保持进程运行，但未取得可操作窗口；原目录五个关键文件SHA-256与计划基线一致。详细剩余项见《VStart6_按钮菜单功能对照修改计划》第15节。

