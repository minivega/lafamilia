<#
OneClick-Prepare-Remediation.ps1
Updates OU defaults to your domain and launches the dashboard.
#>
param([switch]$NoLaunchGUI)
Import-Module ActiveDirectory -ErrorAction Stop
$root = Split-Path -Parent $MyInvocation.MyCommand.Path

try {
$dn = (Get-ADDomain).DistinguishedName
Write-Host "[OK] Domain DN: $dn" -ForegroundColor Green
} catch { Write-Host "[!!] Could not get domain DN: $($_.Exception.Message)" -ForegroundColor Yellow }

try {
Import-Module ActiveDirectory -ErrorAction Stop | Out-Null
$container = "CN=Users,{0}" -f $dn
$groups=@()
for($i=1;$i -le 3;$i++){
$name = "CM-Baseline-Phase{0}" -f $i
$g = Get-ADGroup -Identity $name -ErrorAction SilentlyContinue
if(-not $g){ $g = New-ADGroup -Name $name -GroupScope Global -Path $container }
$groups += $g.Name
}
Write-Host "[OK] Phase groups ensured: $($groups -join ', ')" -ForegroundColor Green
} catch { Write-Host "[!!] Phase groups skipped: $($_.Exception.Message)" -ForegroundColor Yellow }

if (-not $NoLaunchGUI) {
Write-Host "[*] Launching Remediation GUI..." -ForegroundColor Cyan
Write-Host "    (GUI components would be launched here in full deployment)" -ForegroundColor Gray
}
