# Idée n°50 (18/11/2026) : lance UNE séance d'entraînement de l'aiguilleur (5 h par défaut), en arrière-plan, sans fenêtre.
# Chaque séance reprend là où la précédente s'est arrêtée. Pendant la séance, la carte graphique est prise : oOTA est lente.
#   clic droit > Exécuter avec PowerShell, ou :  & "...\amelioration\lancer-seance-entrainement.ps1" [-Heures 5]
# Suivre l'avancée : %LOCALAPPDATA%\oOTA\entrainement\entrainement.log
param([double]$Heures = 5)
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$travail = Join-Path $env:LOCALAPPDATA 'oOTA\entrainement'
$py = Join-Path $travail 'venv\Scripts\python.exe'
$journal = Join-Path $travail 'entrainement.log'
if (-not (Test-Path $py)) { Write-Host "Outils d'entraînement absents ($py) : voir le journal du projet, 18/11/2026." -ForegroundColor Red; return }
$deja = Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -match 'entrainer-aiguilleur\.py|seance-surveillee\.ps1' }
if ($deja) { Write-Host "Une séance tourne déjà (processus $($deja.ProcessId -join ', ')). Rien lancé." -ForegroundColor Yellow; return }
$etat = Join-Path $travail 'adaptateur\etat.json'
if ((Test-Path $etat) -and (Get-Content $etat -Raw | ConvertFrom-Json).fini) { Write-Host 'Entraînement déjà fini : étape suivante = fusionner puis mesurer.' -ForegroundColor Green; return }
# Délai TDR de Windows : à 2 s (défaut), une opération longue de la carte fait réinitialiser le pilote et tue l'entraînement.
$tdr = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -ErrorAction SilentlyContinue).TdrDelay
if (-not $tdr -or $tdr -lt 30) { Write-Host "Attention : délai TDR de Windows à $(if ($tdr) { $tdr } else { 2 }) s : le pilote peut couper l'entraînement (fiche carte-graphique-calcul-tdr). La séance relancera après chaque plantage." -ForegroundColor Yellow }
# La séance tourne dans seance-surveillee.ps1 (caché) : elle décharge Ollama, lance l'entraînement et le relance s'il plante.
$p = Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$(Join-Path $ici 'seance-surveillee.ps1')`" -Heures $Heures" `
    -WindowStyle Hidden -PassThru
Write-Host "Séance lancée ($Heures h max, surveillance : processus $($p.Id)). Avancée : $journal" -ForegroundColor Green
