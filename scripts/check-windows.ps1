# Installs the Windows service on this machine, the way its README says, uses the
# result and removes it. Needs an administrator; made for a throwaway machine.
#
#   scripts/check-windows.ps1 <xyzos-...-windows-amd64.zip>
param([Parameter(Mandatory)][string]$Package)

$ErrorActionPreference = 'Stop'
$port = 12793
$base = "http://127.0.0.1:$port"
$work = Join-Path $env:RUNNER_TEMP 'xyzos-check'
$program = Join-Path $env:ProgramFiles 'XYZOS\xyzos.exe'
$log = Join-Path $env:ProgramData 'XYZOS\logs\xyzos.log'

function Assert([bool]$Condition, [string]$Message) {
    if ($Condition) { return }
    if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log -Tail 30 | Out-Host }
    throw "check failed: $Message"
}
function Invoke-Script([string]$Name, [string[]]$Arguments) {
    # The version of PowerShell that every Windows has.
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $work "XYZOS\$Name") @Arguments | Out-Host
    Assert ($LASTEXITCODE -eq 0) "$Name ended with $LASTEXITCODE"
}
function Send([string]$Action, [hashtable]$Body) {
    $headers = @{ 'X-XYZOS-Setup' = $Action; Origin = $base }
    (Invoke-WebRequest -Uri "$base/setup" -Method Post -Headers $headers -Body $Body -UseBasicParsing).StatusCode
}
function Wait-State([string]$State) {
    foreach ($attempt in 1..60) {
        if ((& $program health-check 2>$null) -eq $State) { return }
        Start-Sleep -Milliseconds 500
    }
    Assert $false "the state never became $State"
}

Expand-Archive -LiteralPath $Package -DestinationPath $work -Force
Invoke-Script 'install.ps1' @('-Access', 'lan', '-Port', "$port")
Wait-State 'waiting for setup'
$bytes = [byte[]]::new(12)
[Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
$password = 'Check-' + [Convert]::ToBase64String($bytes)
Assert ((Send 'submit' @{ admin_username = 'admin'; admin_password = $password; admin_password_confirm = $password; entry_mode = 'random'; db_driver = 'sqlite' }) -eq 200) 'the installation'
Wait-State 'ok'
$address = $base + (& $program login-entry)
$page = Invoke-WebRequest -Uri $address -Headers @{ Accept = 'text/html' } -UseBasicParsing
Assert ($page.StatusCode -eq 200) 'the login page'
$source = [regex]::Match($page.Content, 'src="([^"]+\.js)"').Groups[1].Value
Assert ($source -ne '') 'the login page has no script'
$script = Invoke-WebRequest -Uri ([Uri]::new([Uri]$address, $source)) -UseBasicParsing
Assert ("$($script.Headers['Content-Type'])".StartsWith('text/javascript')) 'the type of the scripts'
& $program reset-password | Out-Null
Assert ($LASTEXITCODE -eq 0) 'the password could not be reset'

# The service account can write its data, ordinary users cannot read it.
$users = (Get-Acl -LiteralPath (Join-Path $env:ProgramData 'XYZOS')).Access | Where-Object { $_.IdentityReference -match 'Users|Everyone' }
Assert (-not $users) 'other users can read the data'

Invoke-Script 'install.ps1' @()
Assert (Test-Path -LiteralPath "$program.previous") 'the previous program was not kept'
Wait-State 'ok'
Invoke-Script 'uninstall.ps1' @('-Yes')
Assert (-not (Get-Service -Name XYZOS -ErrorAction SilentlyContinue)) 'the service is still there'
Assert (-not (Test-Path -LiteralPath $program)) 'the program is still there'
Assert (Test-Path -LiteralPath (Join-Path $env:ProgramData 'XYZOS\accounts.sqlite')) 'the removal removed data'
Write-Host "installed, updated and removed $(Split-Path -Leaf $Package)"
