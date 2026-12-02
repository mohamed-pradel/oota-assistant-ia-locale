# Télécharge un modèle Hugging Face avec curl dans modeles\<nom> (reprend si coupé).
# Sur ce PC, le téléchargeur Python de Hugging Face reste bloqué à 0 octet ; curl marche.
# Exemple : .\telecharger-modele.ps1 -Modele "Qwen/Qwen3.5-4B"
param([Parameter(Mandatory = $true)][string]$Modele)
$dossier = $PSScriptRoot
$python = Join-Path $dossier ".venv\Scripts\python.exe"
$cible = Join-Path $dossier ("modeles\" + ($Modele -split "/")[-1])
New-Item -ItemType Directory -Force $cible | Out-Null
$fichiers = & $python -c "from huggingface_hub import HfApi;print('\n'.join(s.rfilename for s in HfApi().model_info('$Modele').siblings))" 2>$null
if (-not $fichiers) { Write-Host "Liste des fichiers introuvable pour $Modele" -ForegroundColor Red; exit 1 }
foreach ($f in $fichiers) {
    $f = $f.Trim(); if (-not $f) { continue }
    $sortie = Join-Path $cible $f
    New-Item -ItemType Directory -Force (Split-Path $sortie) | Out-Null
    Write-Host "Téléchargement : $f"
    for ($essai = 1; $essai -le 20; $essai++) {
        curl.exe -L -C - --retry 5 --retry-delay 10 -s -S -o $sortie "https://huggingface.co/$Modele/resolve/main/$f"
        if ($LASTEXITCODE -eq 0 -or $LASTEXITCODE -eq 33) { break }
        Write-Host "  coupure (code $LASTEXITCODE), reprise $essai/20..." -ForegroundColor Yellow
        Start-Sleep 15
    }
    if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne 33) { Write-Host "Échec : $f" -ForegroundColor Red; exit 1 }
}
Set-Content -Path (Join-Path $cible ".complet") -Value (Get-Date -Format s)
Write-Host "Modèle prêt dans $cible" -ForegroundColor Green
exit 0
