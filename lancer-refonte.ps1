# Lance (ou reprend) la session Claude Code de la refonte de l'aiguillage d'oOTA.
#   .\lancer-refonte.ps1            -> nouvelle session qui lit REFONTE_AIGUILLAGE.md
#   .\lancer-refonte.ps1 -Reprendre -> reprend la dernière conversation de ce dossier
param([switch]$Reprendre)
Set-Location $PSScriptRoot
$host.UI.RawUI.WindowTitle = "Refonte aiguillage oOTA"
if ($Reprendre) {
    claude --continue
} else {
    claude "Lis REFONTE_AIGUILLAGE.md (et CONSIGNES.md) puis fais toute la refonte, étape par étape, en reprenant à la première étape non cochée. L'utilisateur a donné le feu vert pour tout : agis sans redemander, réponds en français, coche chaque étape et écris le carnet de bord dès qu'elle est finie."
}
