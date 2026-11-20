# Idée n°50 (18/11/2026) : arrête la séance d'entraînement EN COURS, à tout moment, sans rien perdre.
# Le script d'entraînement finit l'exemple en cours (3 min au plus), applique ce qu'il a appris, sauvegarde et s'arrête.
# La prochaine séance (lancer-seance-entrainement.ps1) reprend exactement à l'exemple suivant.
#   clic droit > Exécuter avec PowerShell, ou :  & "...\amelioration\arreter-seance-entrainement.ps1" [-ToutDeSuite]
# -ToutDeSuite : coupe immédiatement (perd au plus les ~20 min depuis la dernière sauvegarde). Seulement en cas d'urgence.
param([switch]$ToutDeSuite)
$travail = Join-Path $env:LOCALAPPDATA 'oOTA\entrainement'
$proc = @(Get-CimInstance Win32_Process -Filter "Name='python.exe'" | Where-Object { $_.CommandLine -match 'entrainer-aiguilleur\.py' })
if (-not $proc) { Write-Host 'Aucune séance d''entraînement ne tourne.' -ForegroundColor Yellow; return }
if ($ToutDeSuite) {
    Set-Content (Join-Path $travail 'COUPER') 'coupé' -Encoding UTF8    # pour que seance-surveillee.ps1 ne relance pas
    $proc | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -Confirm:$false }
    Write-Host 'Séance coupée tout de suite. La prochaine reprendra à la dernière sauvegarde.' -ForegroundColor Yellow; return
}
Set-Content (Join-Path $travail 'ARRETER') 'arrêt demandé' -Encoding UTF8
Write-Host 'Arrêt demandé : l''exemple en cours se termine puis tout est sauvegardé (3 min au plus)...' -ForegroundColor Cyan
$debut = Get-Date
while (Get-Process -Id $proc[0].ProcessId -ErrorAction SilentlyContinue) {
    if (((Get-Date) - $debut).TotalMinutes -gt 10) { Write-Host 'Toujours en cours après 10 min : relancer avec -ToutDeSuite si besoin.' -ForegroundColor Red; return }
    Start-Sleep 5
}
$e = Get-Content (Join-Path $travail 'adaptateur\etat.json') -Raw | ConvertFrom-Json
Write-Host "Séance arrêtée et sauvegardée (exemple $($e.exemple)). La carte graphique est libre." -ForegroundColor Green
