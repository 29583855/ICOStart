+系统链接
我的电脑|*Explorer.exe /n,::{20D04FE0-3AEA-1069-A2D8-08002B30309D}|#System\Computer
我的文档|*Explorer.exe /n,::{450D8FBA-AD25-11D0-98A8-0800361B1103}|#System\MyDocument
控制面板|*rundll32.exe shell32.dll,Control_RunDLL|#System\ControlPanel
回收站|*Explorer.exe /n,::{645FF040-5081-101B-9F08-00AA002F954E}|#System\Recycle
Internet Explorer|#IE|SS:\Program Files\Internet Explorer\iexplore.exe
网上邻居|*Explorer.exe /n,::{208D2C60-3AEA-1069-A2D7-08002B30309D}|#System\NetWork
资源管理器|Explorer.exe|#System\Explorer
打印机和传真|*Explorer.exe /n,::{2227A280-3AEA-1069-A2DE-08002B30309D}|#System\Printer
注册表编辑器|*Regedit.exe|#System\Regedit
命令提示符|cmd.exe|#System\Cmd
文件夹选项|#FolderOption|#System\FolderOptions
+系统操作
关闭计算机|#ShutDown|#System\ShutDown
重启计算机|#ReBoot|#System\ReBoot
注销计算机|#LogOut|#System\LogOut
锁定计算机|#LockMe|#System\LockMe
待机|#Suspend|#System\Suspend
休眠|#Dormancy|#System\Dormancy
屏幕保护|#ScreenSavers|#System\ScreenSavers
关闭显示器|#MonitorOff|#System\Monitor
音量增加|>1+|#System\MMSYSI
音量减少|>1-|#System\MMSYSR
静音切换|>1*|#System\Mute
打开光驱|#OpenCDRom|#System\OpenCDRom
关闭光驱|#CloseCDRom|#System\CloseCDRom
打开/关闭光驱|#OCCDRom|#System\OCCDRom
打开并延迟关闭光驱|#O-CCDRom|#System\O-CCDRom
+特殊功能
隐藏/显示桌面图标|#S-HDeskTop|#System\DeskTop
隐藏/显示任务栏|#S-HTaskBar|#System\TaskBar
清空回收站|#EmptyRecycle|#System\Recycle
清空IE地址栏记录|#ClearIEUrl|#System\ClearIEUrl
清空IE历史记录|#ClearIEHistory|#System\ClearIEHistory
清空IECookies|#ClearCookies|#System\ClearCookies
清空IE临时文件|#ClearIETempFiles|#System\ClearIETempFiles
清空最近访问文档|#ClearRecent|#System\ClearRecent
清空某目录|#ClearFolder|#System\ClearFolder
控制进程内存|#SetProcessMemory|#System\SetProcessMemory
结束进程|#KillProgram|#System\KillProgram
关闭当前窗口|#CloseActWindow|#System\CloseActWindow
结束当前窗口进程|#KillActWindowProc|#System\KillActWindowProc
最小化当前窗体到托盘|#MinToTray|#System\MinToTray
隐藏/显示窗口|#ShowWindow|#System\ShowWindow
隐藏/显示当前窗口|#ShowActWindow|#System\ShowActWindow
切换置顶当前窗口|#TopActWindow|#System\TopActWindow
+控制面板
添加或删除程序|?appwiz.cpl|#System\Appwiz
Internet 选项|?inetcpl.cpl|#System\Inetcpl
用户帐户|?nusrmgr.cpl|#System\Nusrmgr
区域和语言选项|?intl.cpl|#System\Intl
电话和调制解调器选项|?telephon.cpl|#System\Telephon
辅助功能选项|?access.cpl|#System\Access
电源选项|?powercfg.cpl|#System\Powercfg
游戏控制器|?joy.cpl|#System\Joy
网络连接|?ncpa.cpl|#System\Internet
显示|?desk.cpl|#System\Desk
系统|?sysdm.cpl|#System\Sysdm
设备管理器|?hdwwiz.cpl|#System\Hdwwiz
鼠标|?main.cpl|#System\Mouse
键盘|?main.cpl @1,,1|#System\Keyboard
声音和音频设备|?MMSYS.CPL|#System\MMSYS
日期和时间|?timedate.cpl|#System\Timedate