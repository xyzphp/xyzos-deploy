# Installs XYZOS as a Windows service, or updates the installed one. Docker is not needed.
#
#   install.cmd                          asks and installs
#   install.ps1 -Access lan -Port 12781  asks nothing
[CmdletBinding()]
param(
    [ValidateSet('', 'local', 'lan')]
    [string]$Access = '',
    [ValidateRange(0, 65535)]
    [int]$Port = 0
)

$ErrorActionPreference = 'Stop'
$source = Join-Path $PSScriptRoot 'xyzos.exe'
$programDir = Join-Path $env:ProgramFiles 'XYZOS'
$program = Join-Path $programDir 'xyzos.exe'
$settings = Join-Path $programDir 'xyzos.env'
$dataDir = Join-Path $env:ProgramData 'XYZOS'
$shortcut = Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs\XYZOS.url'
$system = '*S-1-5-18'
$administrators = '*S-1-5-32-544'
$account = 'NT SERVICE\XYZOS'

function Invoke-Native([string]$File, [string[]]$Arguments) {
    & $File @Arguments | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "$(Split-Path -Leaf $File) $($Arguments[0]) 失败，退出码 $LASTEXITCODE" }
}

function Test-PortFree([int]$Number) {
    -not (Get-NetTCPConnection -State Listen -LocalPort $Number -ErrorAction SilentlyContinue)
}

function Wait-Running {
    # Windows PowerShell takes discarded error output of a program for a failure.
    $ErrorActionPreference = 'Continue'
    foreach ($attempt in 1..60) {
        $state = & $program health-check 2>$null
        if ($LASTEXITCODE -eq 0) { return $state }
        Start-Sleep -Seconds 1
    }
    throw "服务没有正常启动，请查看 $dataDir\logs\xyzos.log"
}

if (-not [Environment]::Is64BitOperatingSystem) { throw '需要 64 位 Windows' }
if (-not (Test-Path -LiteralPath $source)) { throw '请先解压整个压缩包，再运行安装' }

$identity = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $identity.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host '安装系统服务需要管理员权限，请在弹出的窗口中确认。'
    $arguments = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-NoExit', '-File', "`"$PSCommandPath`"")
    if ($Access) { $arguments += @('-Access', $Access) }
    if ($Port) { $arguments += @('-Port', $Port) }
    Start-Process powershell.exe -Verb RunAs -ArgumentList $arguments
    exit 0
}

if (Get-Service -Name XYZOS -ErrorAction SilentlyContinue) {
    Write-Host '已经安装过 XYZOS，将更新程序，设置和数据保持不变。'
    Invoke-Native $program @('service', 'stop')
    # The service reports its end shortly before its file is released.
    Get-Process -Name xyzos -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $program } |
        Wait-Process -Timeout 30 -ErrorAction SilentlyContinue
    Copy-Item -LiteralPath $program -Destination "$program.previous" -Force
    Copy-Item -LiteralPath $source -Destination $program -Force
    Invoke-Native $program @('service', 'start')
    $null = Wait-Running
    Write-Host "已更新到 $(& $program version)"
    exit 0
}

if (-not $Access) {
    Write-Host ''
    Write-Host '谁可以使用：'
    Write-Host '  1) 只有这台电脑'
    Write-Host '  2) 同一局域网的其他设备（会在 Windows 防火墙中放行这个端口）'
    $answer = Read-Host '请输入 1 或 2 [1]'
    $Access = switch ($answer) { '' { 'local' } '1' { 'local' } '2' { 'lan' } default { throw '请输入 1 或 2' } }
}
if (-not $Port) {
    $answer = Read-Host '访问端口 [12781]'
    $Port = if ($answer) { [int]$answer } else { 12781 }
}
if ($Port -lt 1 -or $Port -gt 65535) { throw "端口 $Port 无效" }
if (-not (Test-PortFree $Port)) { throw "端口 $Port 已被占用，请换一个端口" }

New-Item -ItemType Directory -Force -Path $programDir, $dataDir | Out-Null
Copy-Item -LiteralPath $source -Destination $program -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'licenses') -Destination $programDir -Recurse -Force
$bind = if ($Access -eq 'lan') { '0.0.0.0' } else { '127.0.0.1' }
$remote = if ($Access -eq 'lan') { 'true' } else { 'false' }
[IO.File]::WriteAllLines($settings, @(
    '# 修改后在「服务」中重新启动 XYZOS 生效。'
    "LISTEN_ADDR=${bind}:$Port"
    "DATA_DIR=$dataDir"
    '# 其他设备可以打开安装页，但拒绝从公网直接连接。'
    "SETUP_REMOTE=$remote"
    '# 未登录时打开地址会看到登录页。'
    'LOGIN_REDIRECT=true'
    '# 服务账号没有使用 Docker Desktop 的权限。'
    'LOCAL_DOCKER=0'
))

Invoke-Native $program @('service', 'install')
# The account of the service exists from here on. It may write to the data and
# read its settings; other users of this computer can do neither.
Invoke-Native 'icacls.exe' @($dataDir, '/inheritance:r', '/grant:r', "${system}:(OI)(CI)F", "${administrators}:(OI)(CI)F", "${account}:(OI)(CI)M", '/Q')
Invoke-Native 'icacls.exe' @($settings, '/inheritance:r', '/grant:r', "${system}:F", "${administrators}:F", "${account}:R", '/Q')
if ($Access -eq 'lan') {
    New-NetFirewallRule -DisplayName 'XYZOS' -Name 'XYZOS' -Direction Inbound -Action Allow -Protocol TCP `
        -LocalPort $Port -Program $program -Profile Private, Domain | Out-Null
}
Invoke-Native $program @('service', 'start')
$state = Wait-Running

$address = "http://127.0.0.1:$Port/"
[IO.File]::WriteAllLines($shortcut, @('[InternetShortcut]', "URL=$address"))
Write-Host ''
Write-Host "XYZOS 已启动：$address"
if ($Access -eq 'lan') {
    $config = Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway } | Select-Object -First 1
    if ($config) { Write-Host "其他设备打开：http://$($config.IPv4Address.IPAddress):$Port/" }
}
if ($state -ne 'ok') { Write-Host '请马上打开并创建管理员账号，最先完成的人会成为管理员。' }
Write-Host '以后可以从开始菜单中的「XYZOS」打开。'
Start-Process $address
