# Les fenêtres « oOTA demande ta permission » : quand, pour quelle demande, quoi, et ta réponse (17/11/2026).
# Journal écrit par corbeille.ps1 : %LOCALAPPDATA%\oOTA\permissions.jsonl
#   permissions.ps1            les 20 dernières
#   permissions.ps1 -Nombre 50
param([int]$Nombre = 20)
$f = Join-Path $env:LOCALAPPDATA 'oOTA\permissions.jsonl'
if (-not (Test-Path $f)) { "Aucune fenêtre de permission pour l'instant."; exit 0 }
$lignes = @(Get-Content $f -Encoding UTF8 | ForEach-Object { try { $_ | ConvertFrom-Json } catch {} })
# une fenêtre = 2 lignes (« en attente » puis la réponse) : on garde la dernière ligne de chaque fenêtre
$fenetres = @($lignes | Group-Object id | ForEach-Object { $_.Group[-1] } | Sort-Object date | Select-Object -Last $Nombre)
"Fenêtres de permission : $($fenetres.Count) (les plus récentes en bas)"
foreach ($p in $fenetres) {
    $rep = switch -Regex ($p.reponse) { '^oui' { 'OUI (autorisé)' } '^en attente' { 'SANS RÉPONSE (fenêtre fermée ou commande arrêtée)' } '^non$' { 'NON (refusé)' } default { "NON ($($p.reponse))" } }
    ""
    "[$(([datetime]$p.date).ToString('dd/MM HH:mm:ss'))] $($p.qui) voulait $($p.action) : $($p.cible)"
    "   ta demande : « $($p.demande) »"
    "   commande   : $($p.commande)"
    "   réponse    : $rep"
}
