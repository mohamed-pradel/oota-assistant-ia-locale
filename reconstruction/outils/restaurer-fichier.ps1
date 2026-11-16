# restaurer-fichier.ps1 : voir ce que Goose a lancé et remettre un fichier comme il était AVANT une de ses commandes.
# 16/11/2026 (idée n°15). Les copies sont faites par corbeille.ps1 (chargé avant chaque commande de Goose), gardées 14 jours.
# Usage :
#   restaurer-fichier.ps1                          -> les 20 dernières commandes de Goose (et les fichiers copiés)
#   restaurer-fichier.ps1 -Derniers 50             -> plus de commandes
#   restaurer-fichier.ps1 -Copies                  -> les fichiers qui ont une copie (le plus récent en premier)
#   restaurer-fichier.ps1 -Fichier "C:\...\x.txt"  -> remet la DERNIÈRE copie de ce fichier (la version actuelle est copiée avant)
#   restaurer-fichier.ps1 -Fichier "..." -Avant "2026-11-16T03:00" -> remet la copie faite juste avant cette heure
param([int]$Derniers = 20, [switch]$Copies, [string]$Fichier, [string]$Avant)
$ErrorActionPreference = 'Stop'
$journal = Join-Path $env:LOCALAPPDATA 'oOTA\commandes-goose.jsonl'
if (-not (Test-Path $journal)) { "Aucune commande de Goose notée pour l'instant ($journal)."; return }
$lignes = @(Get-Content $journal -Encoding UTF8 | Where-Object { $_.Trim() } | ForEach-Object { try { $_ | ConvertFrom-Json } catch {} })

$toutesCopies = @(foreach ($l in $lignes) { foreach ($c in @($l.copies)) { if ($c -and (Test-Path -LiteralPath $c.copie)) { [pscustomobject]@{ date = $l.date; fichier = $c.fichier; copie = $c.copie; commande = $l.commande } } } })

if ($Fichier) {
    $plein = [IO.Path]::GetFullPath($Fichier)
    $choix = @($toutesCopies | Where-Object { $_.fichier -eq $plein } | Sort-Object date)
    if ($Avant) { $choix = @($choix | Where-Object { $_.date -lt $Avant }) }
    if (-not $choix.Count) { "Aucune copie de « $plein »$(if ($Avant) { " avant $Avant" }). Fichiers copiés : restaurer-fichier.ps1 -Copies"; return }
    $c = $choix[-1]
    if (Test-Path -LiteralPath $plein) {   # la version actuelle n'est pas perdue : elle est copiée à côté des autres
        $sauve = Join-Path (Split-Path $c.copie) ((Get-Date -Format 'HHmmss-fff') + '_actuel-avant-restauration_' + (Split-Path $plein -Leaf))
        Copy-Item -LiteralPath $plein -Destination $sauve -Force
        "Version actuelle gardée : $sauve"
    } else { New-Item -ItemType Directory -Path (Split-Path $plein) -Force | Out-Null }
    Copy-Item -LiteralPath $c.copie -Destination $plein -Force
    "RESTAURÉ : $plein (version d'avant la commande du $($c.date) : $($c.commande))"
    return
}

if ($Copies) {
    if (-not $toutesCopies.Count) { "Aucun fichier copié pour l'instant."; return }
    $toutesCopies | Sort-Object date -Descending | Select-Object -First $Derniers | ForEach-Object { "{0}  {1}`n    commande : {2}" -f $_.date, $_.fichier, $(if ($_.commande.Length -gt 150) { $_.commande.Substring(0, 150) + '…' } else { $_.commande }) }
    return
}

$lignes | Select-Object -Last $Derniers | ForEach-Object {
    $etat = if ($_.refuse) { 'REFUSÉE' } else { '' }
    $cmd = if ($_.commande.Length -gt 200) { $_.commande.Substring(0, 200) + '…' } else { $_.commande }
    "{0} {1} [{2}]`n    {3}" -f $_.date, $etat, $_.dossier, $cmd
    foreach ($c in @($_.copies)) { if ($c) { "    copie avant : $($c.fichier)" } }
}
