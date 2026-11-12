---
name: diagnostic-securite-windows
description: Diagnostic de sécurité et de performance Windows en lecture seule (cryptominer, processus suspects, réseau, démarrage auto, Defender). À utiliser quand le PC chauffe, rame ou semble infecté.
---

# Diagnostic sécurité Windows (LECTURE SEULE)

Règle absolue : ne rien supprimer, désactiver ni modifier. Uniquement observer et faire un rapport.

## Étape 1 — Mesurer le CPU réel sur 5 secondes
```powershell
$n=(Get-CimInstance Win32_ComputerSystem).NumberOfLogicalProcessors; $a=Get-Process|Select Id,ProcessName,CPU; Start-Sleep 5; Get-Process | % { $o=$a|? Id -eq $_.Id; if($o -and $_.CPU){[pscustomobject]@{Nom=$_.ProcessName;PID=$_.Id;CPU_pct=[math]::Round((($_.CPU-$o.CPU)/5/$n)*100,1)}} } | Sort CPU_pct -Desc | Select -First 10
```

## Étape 2 — Processus hors dossiers normaux et non signés
```powershell
Get-Process | ? { $_.Path -and $_.Path -notmatch '^C:\\(Windows|Program Files)' } | Select ProcessName,Id,Path -Unique
Get-Process | ? Path | Select -Expand Path -Unique | % { $s=Get-AuthenticodeSignature $_; if($s.Status -ne 'Valid'){"$($s.Status) => $_"} }
```
Suspect : un exe dans AppData/Temp/ProgramData, non signé, ou un nom système (svchost, csrss…) hors de C:\Windows\System32.

## Étape 3 — Connexions vers des ports de minage
```powershell
Get-NetTCPConnection | ? { $_.RemotePort -in 3333,4444,5555,7777,14444,45700 } | Select OwningProcess,RemoteAddress,RemotePort,State
Get-CimInstance Win32_Process | ? { $_.CommandLine -match 'stratum|xmrig|randomx|--donate|nicehash' } | Select Name,ProcessId,CommandLine
```

## Étape 4 — Démarrage automatique
```powershell
Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run','HKLM:\Software\Microsoft\Windows\CurrentVersion\Run','HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'
Get-ScheduledTask | ? { $_.TaskPath -notlike '\Microsoft\*' } | Select TaskPath,TaskName,State,@{n='Action';e={$_.Actions.Execute}}
```

## Étape 5 — Extensions Chrome (noms réels)
Dossier : `$env:LOCALAPPDATA\Google\Chrome\User Data\<Profil>\Extensions\<id>\<version>\manifest.json`.
Extensions à risque déjà rencontrées : Hola VPN, VPN gratuits avec droits proxy + management.

## Étape 6 — Defender
```powershell
Get-MpComputerStatus | Select RealTimeProtectionEnabled,AntivirusSignatureLastUpdated,QuickScanEndTime,FullScanEndTime
Get-MpThreatDetection | Sort InitialDetectionTime -Desc | Select -First 10
& "$env:ProgramFiles\Windows Defender\MpCmdRun.exe" -Scan -ScanType 3 -File "<chemin>" -DisableRemediation   # analyse un fichier SANS quarantaine
```
Les exclusions Defender et la restauration de quarantaine demandent les droits admin : les noter dans le rapport.

## Pièges connus
- Les cracks de jeux (repacks) sont la première source de trojans/miners.
- Un miner peut se mettre en pause quand l'utilisateur est actif : proposer une surveillance de 30 min PC inactif.
- Steam/Windows Update qui téléchargent font monter réseau et CPU : ce n'est pas un miner.

## Rapport final
Classer en : suspect (risque élevé/moyen/faible + pourquoi), normal, étapes sautées (admin), actions proposées avec commandes.
