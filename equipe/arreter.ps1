# Arrête l'interface web de l'équipe et décharge les modèles de la mémoire (rien n'est supprimé).
$url = 'http://127.0.0.1:8765'
try {
    Invoke-RestMethod "$url/api/arreter" -Method Post -Headers @{ 'X-OOTA' = '1' } -ContentType 'application/json' -Body '{}' -TimeoutSec 5 | Out-Null
    Write-Host "Interface arrêtée." -ForegroundColor Green
} catch { Write-Host "L'interface ne tournait pas." -ForegroundColor DarkGray }

try {
    $charges = (Invoke-RestMethod 'http://127.0.0.1:11434/api/ps' -TimeoutSec 5).models
    foreach ($m in $charges) {
        Invoke-RestMethod 'http://127.0.0.1:11434/api/generate' -Method Post -ContentType 'application/json' -Body (@{ model = $m.name; keep_alive = 0 } | ConvertTo-Json) -TimeoutSec 60 | Out-Null
        Write-Host "  modèle déchargé : $($m.name)" -ForegroundColor DarkGray
    }
} catch { Write-Host "Ollama ne répond pas (rien à décharger)." -ForegroundColor DarkGray }
Write-Host "Mémoire rendue à Windows." -ForegroundColor Green
Start-Sleep 2
