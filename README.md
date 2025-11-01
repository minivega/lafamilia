# CentralMed Security Platform
**Created by Adam Alotaibi, Chief Information Officer**

Internal, agentless platform providing:
- **Remediation** — GPO-based hardening with GUI, snapshots, phase rollout, app-compat deferrals.
- **Analyzer** — GPO/SYSTEM metrics collector (disk/memory/uptime) to hardened SMB3 share + viewer.

## Quick Start
```powershell
Set-ExecutionPolicy Bypass -Scope Process -Force
.\INSTALL.ps1 -FileServerName "$env:COMPUTERNAME" -TargetsOU "OU=Testing-Remediation,DC=CentroMed,DC=local"
```
