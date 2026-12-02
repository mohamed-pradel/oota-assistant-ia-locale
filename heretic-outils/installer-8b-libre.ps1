# installer-8b-libre.ps1 (02/12/2026) : installe le 8B libre d'oOTA (qwen3-8b-libre) sans faire tourner Heretic soi-même.
# Pourquoi : sur une carte de 6 Go, Heretic ne peut pas traiter un 8B (même en 4 bits, il faut plus de mémoire vidéo pendant les
# essais). On prend donc un Qwen3-8B déjà passé par Heretic et publié avec ses mesures et de quoi le refaire à l'identique :
# saidutta69/Qwen3-8B-heretic (Heretic 1.4.0 : 10 refus sur 100 au lieu de 100, KL 0,037 ; dossier reproduce/).
# Étapes : télécharge le Q8_0 (8,7 Go, reprend si coupé), vérifie son empreinte SHA256 (celle annoncée par Hugging Face),
# le recompresse en Q3_K_M (comme qwen3:8b-q3 : il tient presque entier dans 6 Go), puis « ollama create qwen3-8b-libre ».
# Il faut llama.cpp (llama-quantize.exe) dans ..\outils-llama.cpp\binaires (voir convertir-pour-ollama.ps1).
# Usage : .\installer-8b-libre.ps1 [-GarderQ8]
param([switch]$GarderQ8)
$ici = $PSScriptRoot
$depot = 'saidutta69/Qwen3-8B-heretic'; $nomQ8 = 'Qwen3-8B-heretic-Q8_0.gguf'
$dossier = Join-Path $ici 'modeles\Qwen3-8B-heretic-saidutta69'; New-Item -ItemType Directory -Force $dossier | Out-Null
$q8 = Join-Path $dossier $nomQ8; $q3 = Join-Path $ici 'modeles\qwen3-8b-libre-Q3_K_M.gguf'
$quantize = Join-Path (Split-Path $ici) 'outils-llama.cpp\binaires\llama-quantize.exe'
if (-not (Test-Path $quantize)) { Write-Host "Manque llama-quantize.exe : $quantize" -ForegroundColor Red; exit 1 }
# 1. empreinte attendue (Hugging Face)
$info = (Invoke-RestMethod "https://huggingface.co/api/models/$depot/tree/main" -TimeoutSec 30) | Where-Object { $_.path -eq $nomQ8 }
if (-not $info) { Write-Host "Fichier $nomQ8 introuvable sur $depot" -ForegroundColor Red; exit 1 }
# 2. téléchargement (un seul curl à la fois : deux téléchargements sur le même fichier l'abîment)
if (-not (Test-Path $q8) -or (Get-Item $q8).Length -ne [int64]$info.size) {
    Write-Host "Téléchargement de $nomQ8 ($([math]::Round($info.size / 1GB, 1)) Go)…" -ForegroundColor Cyan
    for ($i = 1; $i -le 20; $i++) {
        curl.exe -L -C - --retry 5 --retry-delay 10 -s -S -o $q8 "https://huggingface.co/$depot/resolve/main/$nomQ8"
        if ((Test-Path $q8) -and (Get-Item $q8).Length -eq [int64]$info.size) { break }
        Write-Host "  coupure, reprise $i/20…" -ForegroundColor Yellow; Start-Sleep 15
    }
}
Write-Host "Vérification de l'empreinte…" -ForegroundColor Cyan
$h = (Get-FileHash $q8 -Algorithm SHA256).Hash.ToLower()
if ($h -ne [string]$info.lfs.oid) { Write-Host "Empreinte différente ($h) : fichier abîmé, supprime-le et relance." -ForegroundColor Red; exit 1 }
# 3. recompression Q3_K_M, 4. Ollama
Write-Host "Compression Q3_K_M…" -ForegroundColor Cyan
& $quantize --allow-requantize $q8 $q3 Q3_K_M; if ($LASTEXITCODE -ne 0) { exit 1 }
Push-Location (Join-Path $ici 'modeles'); try { & ollama create qwen3-8b-libre -f Modelfile-qwen3-8b-libre } finally { Pop-Location }
if ($LASTEXITCODE -ne 0) { exit 1 }
if (-not $GarderQ8) { Remove-Item $q8 }   # 8,7 Go qui ne servent plus (relancer le script les retélécharge)
Write-Host "Prêt : qwen3-8b-libre (oOTA le prend tout seul comme 8B)." -ForegroundColor Green
