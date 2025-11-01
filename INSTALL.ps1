param(
  [string]$FileServerName = $env:COMPUTERNAME,
  [string]$TargetsOU = "OU=Testing-Remediation,DC=CentroMed,DC=local",
  [switch]$SkipAnalyzerPush,
  [switch]$SkipGUI
)
Set-ExecutionPolicy Bypass -Scope Process -Force
Write-Host "Running FirstRun-Configurator.ps1 ..." -ForegroundColor Cyan
.\FirstRun-Configurator.ps1 -FileServerName $FileServerName -TargetsOU $TargetsOU
if (-not $SkipGUI) {
  Write-Host "Launching remediation GUI ..." -ForegroundColor Cyan
  .\OneClick-Prepare-Remediation.ps1
}
