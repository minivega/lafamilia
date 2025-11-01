# Acceptance Tests — CentralMed Security Platform

## Remediation
- Preflight passes and OU reachable
- Phase groups created (CM-Baseline-Phase1..3)
- Controls apply to a pilot phase; RSoP HTML exports for test hosts
- Rollback by removing host from phase group or restoring a GPO snapshot

## Analyzer
- Collector copied to C:\Scripts and scheduled as SYSTEM weekly
- JSON appears in \\<server>\metrics
- Viewer loads table, filters ≤10% free, exports CSV

## Security
- File server: EncryptData=True, RequireSecuritySignature=True
- Client SMB connections show Dialect ≥ 3.x and Encrypted=True
- Tools under C:\Ctools are read-only to computers; hash manifest present
