# Lance (ou reprend) la session Claude Code du plan « oOTA fiable » (PLAN_FIABILITE.md).
#   .\lancer-fiabilite.ps1            -> nouvelle session qui lit PLAN_FIABILITE.md
#   .\lancer-fiabilite.ps1 -Reprendre -> reprend la dernière conversation de ce dossier
param([switch]$Reprendre)
Set-Location $PSScriptRoot
$host.UI.RawUI.WindowTitle = "oOTA fiable (plan de travail)"
if ($Reprendre) {
    claude --continue
} else {
    claude "Lis PLAN_FIABILITE.md (puis CONSIGNES.md, A_AMELIORER.md et REFONTE_AIGUILLAGE.md) et fais tout le plan, étape par étape, en reprenant à la première étape non cochée. L'utilisateur a donné le feu vert pour tout : agis sans redemander, réponds en français, coche chaque étape et écris le carnet de bord dès qu'elle est finie. Il n'est pas chez lui : ne coupe jamais le réseau, le Wi-Fi ni le Bluetooth."
}
