XYZOS Windows 版

不需要 Docker。需要 64 位 Windows 10、11 或 Windows Server 2019 以上版本。

安装为系统服务（推荐）
  1. 解压整个压缩包。
  2. 双击 install.cmd，按提示选择谁可以使用和访问端口。
  3. 在打开的网页中创建管理员账号。
  开机后自动运行。更新时解压新版本，再次双击 install.cmd。

直接运行
  双击 xyzos.exe，浏览器会自动打开。关闭窗口后停止。
  数据保存在 %LOCALAPPDATA%\XYZOS，与安装为服务的数据互不相通。

忘记密码或登录入口
  在开始菜单中搜索 PowerShell，右键「以管理员身份运行」，然后执行：
  & "$env:ProgramFiles\XYZOS\xyzos.exe" reset-password
  & "$env:ProgramFiles\XYZOS\xyzos.exe" login-entry

备份与卸载
  安装为服务时，数据在 C:\ProgramData\XYZOS，停止服务后备份整个目录。
  双击 uninstall.cmd 卸载，数据会保留。

不能在 Windows 服务版中使用
  Docker 应用、容器管理和本机云端智能体。云端智能体可以运行在另一台有 Docker 的
  服务器上，在「系统设置 → AI → 沙箱设置」中添加。
