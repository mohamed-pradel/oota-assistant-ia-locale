# Démarre l'équipe d'IA d'oOTA : vérifie Ollama, lance l'interface web locale, ouvre le navigateur.
# Adresse : http://127.0.0.1:8765 (accessible seulement depuis ce PC)
$ErrorActionPreference = 'Stop'
$ici = $PSScriptRoot
$url = 'http://127.0.0.1:8765'
$host.UI.RawUI.WindowTitle = "oOTA - équipe d'IA"

# 1. Ollama
$ollama = "$env:LOCALAPPDATA\Programs\Ollama\ollama.exe"
function OllamaOK { try { Invoke-RestMethod 'http://127.0.0.1:11434/api/version' -TimeoutSec 3 | Out-Null; $true } catch { $false } }
if (-not (OllamaOK)) {
    Write-Host "Ollama n'est pas lancé : démarrage..." -ForegroundColor Yellow
    $app = "$env:LOCALAPPDATA\Programs\Ollama\ollama app.exe"
    if (Test-Path $app) { Start-Process $app } else { Start-Process $ollama -ArgumentList 'serve' -WindowStyle Hidden }
    for ($i = 0; $i -lt 30 -and -not (OllamaOK); $i++) { Start-Sleep 1 }
}
if (-not (OllamaOK)) { Write-Host "Ollama ne répond pas. Lance-le à la main puis réessaie." -ForegroundColor Red; Read-Host 'Entrée pour fermer'; return }
Write-Host "Ollama : OK" -ForegroundColor Green

# 2. Modèles de l'équipe présents ?
$roles = [IO.File]::ReadAllText("$ici\roles.json", [Text.Encoding]::UTF8) | ConvertFrom-Json
$liste = (& $ollama list | Out-String)
foreach ($p in $roles.complet.PSObject.Properties) {
    $m = $p.Value.modele
    if ($liste -match "(?m)^$([regex]::Escape($m))\s") { Write-Host ("  {0,-13} {1}" -f $p.Name, $m) -ForegroundColor DarkGray }
    else { Write-Host ("  {0,-13} {1}  (absent : le modèle de secours le remplacera)" -f $p.Name, $m) -ForegroundColor Yellow }
}

# 3. Interface (si elle ne tourne pas déjà)
$deja = $false; try { Invoke-WebRequest "$url/api/etat" -UseBasicParsing -TimeoutSec 3 | Out-Null; $deja = $true } catch {}
if (-not $deja) {
    $py = (Get-Command python -ErrorAction SilentlyContinue).Source
    if (-not $py) { Write-Host "Python est introuvable." -ForegroundColor Red; Read-Host 'Entrée pour fermer'; return }
    Start-Process $py -ArgumentList '-I', "`"$ici\interface.py`"" -WorkingDirectory $ici -WindowStyle Hidden
    for ($i = 0; $i -lt 20 -and -not $deja; $i++) { Start-Sleep -Milliseconds 500; try { Invoke-WebRequest "$url/api/etat" -UseBasicParsing -TimeoutSec 3 | Out-Null; $deja = $true } catch {} }
}
if ($deja) { Write-Host "Interface : $url" -ForegroundColor Green; Start-Process $url }
else { Write-Host "L'interface n'a pas démarré. Essaie : python -I `"$ici\interface.py`"" -ForegroundColor Red }
Write-Host "`nPour tout arrêter : equipe\arreter.ps1. Le terminal oOTA (raccourci du Bureau) marche aussi, avec !equipe." -ForegroundColor DarkGray
Start-Sleep 4
