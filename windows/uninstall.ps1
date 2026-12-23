# Removes the XYZOS service and program. Accounts, files and settings stay.
[CmdletBinding()]
param([switch]$Yes)

$ErrorActionPreference = 'Stop'
$programDir = Join-Path $env:ProgramFiles 'XYZOS'
$program = Join-Path $programDir 'xyzos.exe'
$dataDir = Join-Path $env:ProgramData 'XYZOS'
$shortcut = Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs\XYZOS.url'

$identity = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $identity.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process powershell.exe -Verb RunAs -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-NoExit', '-File', "`"$PSCommandPath`"")
    exit 0
}
if (-not (Test-Path -LiteralPath $program)) { throw '没有找到已安装的 XYZOS' }

Write-Host "将停止并卸载 XYZOS。$dataDir 中的账号、文件和密钥会保留。"
if (-not $Yes -and (Read-Host '确认卸载？[y/N]') -notin @('y', 'Y')) { Write-Host '没有改动'; exit 0 }

if (Get-Service -Name XYZOS -ErrorAction SilentlyContinue) {
    & $program service uninstall
    if ($LASTEXITCODE -ne 0) { throw '停止或删除服务失败' }
    # The service reports its end shortly before its file is released.
    Get-Process -Name xyzos -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $program } |
        Wait-Process -Timeout 30 -ErrorAction SilentlyContinue
}
Get-NetFirewallRule -Name 'XYZOS' -ErrorAction SilentlyContinue | Remove-NetFirewallRule
foreach ($path in @($program, "$program.previous", (Join-Path $programDir 'licenses'), $shortcut)) {
    if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force }
}
Write-Host "已卸载。确认不再需要数据后，可以手动删除 $dataDir 和 $programDir"
