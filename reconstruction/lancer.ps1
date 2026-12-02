# Lance Goose en prechargeant le modele en arriere-plan (gain de 17 a 70 s sur la 1re reponse).
# Usage : lancer.ps1 [-Modele qwen3:8b] [-Documents]
param([string]$Modele = 'qwen3.5-4b-libre', [switch]$Documents)

$host.UI.RawUI.WindowTitle = "Goose - $Modele"
Set-Location $env:USERPROFILE

# Prechargement : une requete sans prompt charge le modele en memoire graphique
Start-Job -ArgumentList $Modele -ScriptBlock {
    param($m)
    $body = @{ model = $m; keep_alive = '15m' } | ConvertTo-Json
    try { Invoke-RestMethod 'http://127.0.0.1:11434/api/generate' -Method Post -Body $body -ContentType 'application/json' -TimeoutSec 180 | Out-Null } catch {}
} | Out-Null

$arguments = @('session', '--model', $Modele)
if ($Documents) { $arguments += @('--with-builtin', 'computercontroller') }
& "$env:USERPROFILE\.local\bin\goose.exe" @arguments
