# Entretien du soir (lancé chaque jour par le Planificateur de tâches) :
# 1. journal des échecs  2. mise à jour de la base de connaissances  3. sauvegarde
# Le compte rendu est ajouté à rapports\entretien.log
$ici = $PSScriptRoot
$log = Join-Path $ici 'rapports\entretien.log'
function Etape([string]$titre, [scriptblock]$code) {
    Add-Content $log "`n[$(Get-Date -Format 'yyyy-MM-dd HH:mm')] $titre" -Encoding UTF8
    try { & $code 2>&1 | Select-Object -Last 5 | ForEach-Object { Add-Content $log "  $_" -Encoding UTF8 } }
    catch { Add-Content $log "  ERREUR : $($_.Exception.Message)" -Encoding UTF8 }
}
# Ollama doit tourner pour l'index
if (-not (Get-Process ollama -ErrorAction SilentlyContinue)) {
    $o = "$env:LOCALAPPDATA\Programs\Ollama\ollama app.exe"; if (Test-Path $o) { Start-Process $o; Start-Sleep 15 }
}
Etape 'Journal des échecs' { & powershell -NoProfile -ExecutionPolicy Bypass -File "$ici\journal-echecs.ps1" }
# Python : celui du PATH (installé n'importe où), sinon l'emplacement habituel
$python = (Get-Command python -ErrorAction SilentlyContinue).Source; if (-not $python) { $python = 'C:\Python314\python.exe' }
Etape 'Base de connaissances' { & $python -I "$ici\connaissances.py" index }
Etape 'Sauvegarde' { & powershell -NoProfile -ExecutionPolicy Bypass -File "$ici\sauvegarde.ps1" }
# Le fichier log ne doit pas grossir sans fin
$lignes = @(Get-Content $log -Encoding UTF8); if ($lignes.Count -gt 2000) { $lignes | Select-Object -Last 1000 | Set-Content $log -Encoding UTF8 }
