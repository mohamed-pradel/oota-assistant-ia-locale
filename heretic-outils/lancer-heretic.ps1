# Lance Heretic (outil en ligne de commande, pas un site web) avec la carte graphique.
# Exemple : .\lancer-heretic.ps1 -Modele "Qwen/Qwen3.5-4B"
# Mode nuit (aucune question) : télécharge, fait tous les essais (reprend s'il a été coupé),
# choisit le meilleur compromis (choisir-essai.py) et enregistre le modèle dans modeles\<nom>-heretic :
#   .\lancer-heretic.ps1 -Modele "Qwen/Qwen3.5-4B" -Nuit
# Voir où en sont les essais : .venv\Scripts\python.exe -I choisir-essai.py modeles\<nom> voir
#   (le nom complet du dossier, par ex. "C:\...\heretic\modeles\Qwen3.5-4B")
# Carte de 6 Go : choisir un modèle d'environ 4B maximum ; la compression 4 bits est mise par défaut.
param(
    [Parameter(Mandatory = $true)][string]$Modele,
    [switch]$SansCompression,
    [switch]$Nuit,
    [Parameter(ValueFromRemainingArguments = $true)][string[]]$Autres
)
$dossier = $PSScriptRoot
$heretic = Join-Path $dossier ".venv\Scripts\heretic.exe"
if (-not (Test-Path $heretic)) { Write-Host "Heretic n'est pas installé dans $dossier\.venv" -ForegroundColor Red; exit 1 }
$env:HF_HUB_DISABLE_SYMLINKS_WARNING = "1"
# Le téléchargeur Python de Hugging Face bloque sur ce PC : on télécharge d'abord avec curl.
if (-not (Test-Path $Modele)) {
    $local = Join-Path $dossier ("modeles\" + ($Modele -split "/")[-1])
    if (-not (Test-Path (Join-Path $local ".complet"))) {
        & (Join-Path $dossier "telecharger-modele.ps1") -Modele $Modele
        if ($LASTEXITCODE -ne 0) { exit 1 }
    }
    $Modele = $local
}
# Évite que Heretic utilise le code Python périmé fourni par le modèle au moment d'enregistrer (voir nettoyer-config.py).
if (Test-Path (Join-Path $Modele "config.json")) { & (Join-Path $dossier ".venv\Scripts\python.exe") -I (Join-Path $dossier "nettoyer-config.py") $Modele }
$arguments = @("--model", $Modele)
if (-not $SansCompression) { $arguments += @("--quantization", "BNB_4BIT") }
if ($Nuit) {
    $nom = (Split-Path $Modele -Leaf) + "-heretic"
    $sortie = Join-Path $dossier "modeles\$nom"
    $journal = Join-Path $dossier "modeles\$nom.log"
    $choisir = Join-Path $dossier "choisir-essai.py"
    $python = Join-Path $dossier ".venv\Scripts\python.exe"
    Set-Location $dossier
    Write-Host "Mode nuit : résultat dans $sortie (journal : $journal)" -ForegroundColor Cyan
    # Heretic a besoin d'une vraie console (ses questions la demandent même déjà répondues) : ne pas rediriger sa sortie.
    # Étape 1 : tous les essais, puis Heretic quitte sans rien enregistrer (--model-action= vide).
    # Si une sauvegarde existe, Heretic ignore la ligne de commande : choisir-essai.py la prépare.
    & $python -I $choisir $Modele preparer
    & $heretic @arguments --checkpoint-action continue --trial-index 0 --model-action= @Autres
    # Étape 2 : choisir le meilleur compromis (peu de refus, KL faible), puis l'enregistrer (modèle complet).
    & $python -I $choisir $Modele appliquer 2>&1 | Tee-Object -FilePath $journal -Append
    if ($LASTEXITCODE -ne 0) { Write-Host "Aucun essai assez bon : rien enregistré." -ForegroundColor Red; exit 1 }
    & $heretic @arguments --checkpoint-action continue --save-directory $sortie
    if (Test-Path (Join-Path $sortie "config.json")) { Write-Host "Modèle enregistré dans $sortie" -ForegroundColor Green }
    else { Write-Host "Enregistrement raté, voir $journal" -ForegroundColor Red }
    exit
}
if ($Autres) { $arguments += $Autres }
Set-Location $dossier
& $heretic @arguments
