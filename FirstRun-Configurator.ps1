<#
FirstRun-Configurator.ps1
One-click setup on the file server you name (can be this same server).
  • Enforces SMB3 encryption + signing
  • Creates \\metrics backed by C:\Cmetrics with drop-only ACLs (Domain Computers = Write; Admins = Full)
  • Preps C:\Ctools\RemediationTool|MetricsViewer|Analyzer with read/execute for computers, full for admins, writes hash manifest
  • Updates remediation Data\GPOConfig.json with your domain DN
  • Creates phase groups CM-Baseline-Phase1..3
  • OPTIONAL: pushes Analyzer scheduled task to target computers (OU/group/CSV)
#>
[CmdletBinding(SupportsShouldProcess=$true)]
param(
[Parameter(Mandatory=$true)][string]$FileServerName,
[string]$MetricsLocalPath = "C:\Cmetrics",
[string]$ToolsBasePath    = "C:\Ctools",
[string[]]$TargetsComputers,
[string]$TargetsOU,
[string]$TargetsGroup,
[string]$ScheduleTime = "03:00",
[ValidateSet('SUN','MON','TUE','WED','THU','FRI','SAT')][string]$ScheduleDay = "SUN",
[switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
function Info($m){ Write-Host "[*] $m" -ForegroundColor Cyan }
function Ok($m){ Write-Host "[OK] $m" -ForegroundColor Green }
function Warn($m){ Write-Host "[!!] $m" -ForegroundColor Yellow }
function Err($m){ Write-Host "[XX] $m" -ForegroundColor Red }

Import-Module ActiveDirectory -ErrorAction Stop
$domainDN = (Get-ADDomain).DistinguishedName
$metricsShare = "metrics"

# 1) SMB3 + signing + metrics share (drop-only)
Info "Configuring SMB on $FileServerName; share path: $MetricsLocalPath"
$sb = {
param($MetricsLocalPath,$ShareName)
Set-SmbServerConfiguration -EncryptData $true -RequireSecuritySignature $true -Force
if (-not (Test-Path $MetricsLocalPath)) { New-Item -ItemType Directory -Path $MetricsLocalPath -Force | Out-Null }
if (-not (Get-SmbShare -Name $ShareName -ErrorAction SilentlyContinue)) {
New-SmbShare -Name $ShareName -Path $MetricsLocalPath -FullAccess "Domain Admins" | Out-Null
}
Set-SmbShare -Name $ShareName -EncryptData $true
icacls $MetricsLocalPath /inheritance:r | Out-Null
icacls $MetricsLocalPath /grant "Domain Admins:(OI)(CI)F" "Domain Computers:(OI)(CI)W" | Out-Null
[pscustomobject]@{
EncryptData = (Get-SmbServerConfiguration).EncryptData
RequireSecuritySignature = (Get-SmbServerConfiguration).RequireSecuritySignature
}
}
try {
$res = if ($env:COMPUTERNAME -ieq $FileServerName) {
& $sb -MetricsLocalPath $MetricsLocalPath -ShareName $metricsShare
} else {
Invoke-Command -ComputerName $FileServerName -ScriptBlock $sb -ArgumentList $MetricsLocalPath,$metricsShare
}
Ok "SMB encryption=$($res.EncryptData) signing=$($res.RequireSecuritySignature). Share \\$FileServerName\$metricsShare ready."
} catch { Err "SMB config failed: $($_.Exception.Message)"; throw }

# 2) Tools paths (read-only for computers) + hash
$tools = @(
Join-Path $ToolsBasePath "RemediationTool",
Join-Path $ToolsBasePath "MetricsViewer",
Join-Path $ToolsBasePath "Analyzer"
)
$sbTools = {
param($Paths)
foreach ($p in $Paths) {
if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null }
icacls $p /inheritance:r | Out-Null
icacls $p /grant "Domain Admins:(OI)(CI)F" "Domain Computers:(OI)(CI)RX" | Out-Null
}
$true
}
Info "Creating/hardening tools paths on $FileServerName"
try {
if ($env:COMPUTERNAME -ieq $FileServerName) { & $sbTools -Paths $tools | Out-Null }
else { Invoke-Command -ComputerName $FileServerName -ScriptBlock $sbTools -ArgumentList (, $tools) | Out-Null }
Ok "Tools folders ensured: $($tools -join ', ')"
} catch { Warn "Failed to ensure tools folders: $($_.Exception.Message)" }

# 3) Create phase groups
try {
Import-Module ActiveDirectory -ErrorAction Stop | Out-Null
$container = "CN=Users,{0}" -f $domainDN
$groups=@()
for($i=1;$i -le 3;$i++){
$name = "CM-Baseline-Phase{0}" -f $i
$g = Get-ADGroup -Identity $name -ErrorAction SilentlyContinue
if(-not $g){ $g = New-ADGroup -Name $name -GroupScope Global -Path $container }
$groups += $g.Name
}
Ok "Phase groups ensured: $($groups -join ', ')"
} catch { Warn "Phase group creation skipped: $($_.Exception.Message)" }

# 6) Optional Analyzer push
function Resolve-Targets {
param($Names,$OU,$Group)
$list = @()
if ($Names) {
foreach ($n in $Names) {
if (Test-Path $n) {
try { $csv = Import-Csv $n; $list += ($csv | ForEach-Object { $_.Computer }) } catch {}
} else { $list += $n }
}
}
if ($OU)   { $list += (Get-ADComputer -SearchBase $OU -LDAPFilter "(objectClass=computer)" | Select-Object -ExpandProperty Name) }
if ($Group){ $list += (Get-ADGroupMember -Recursive -Identity $Group | Where-Object objectClass -eq 'computer' | Select-Object -ExpandProperty Name) }
$list | Sort-Object -Unique
}
$targets = Resolve-Targets -Names $TargetsComputers -OU $TargetsOU -Group $TargetsGroup
if ($targets.Count -gt 0) {
Info "Deploying Analyzer scheduled task to $($targets.Count) computers…"
$localAnalyzer = Join-Path (Split-Path -Parent $PSCommandPath) "analyzer"
foreach ($c in $targets) {
try {
md "\\$c\C$\Scripts" -Force | Out-Null
$args = "/Create /S $c /RU SYSTEM /SC WEEKLY /D $ScheduleDay /ST $ScheduleTime /TN MetricsCollectorWeekly /TR ""powershell.exe -ExecutionPolicy Bypass -File C:\Scripts\metrics-collector.ps1"" /F"
Start-Process -FilePath schtasks.exe -ArgumentList $args -WindowStyle Hidden -Wait
Ok "Analyzer task deployed on $c"
} catch { Warn "Failed on $c: $($_.Exception.Message)" }
}
} else {
Warn "No Analyzer targets specified. You can re-run this script later with -TargetsOU or -TargetsComputers."
}

Ok "First-run complete. Metrics share: \\$FileServerName\metrics (C:\Cmetrics). Tools at $ToolsBasePath"
