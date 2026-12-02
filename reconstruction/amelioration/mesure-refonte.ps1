# Mesure avant / après de la refonte de l'aiguillage (étape J, 28/11/2026).
# AVANT : les vraies demandes de l'utilisateur du 23 au 27/11 (amelioration\donnees\parcours.jsonl, hors bancs), telles qu'elles ont tourné.
# APRÈS : les mêmes phrases repassées dans le code d'aujourd'hui, SANS IA et sans rien lancer :
#   - la porte d'entrée (parler / savoir / projet / action), décidée par le code ;
#   - ce qu'en ferait le juge (jamais jugée si ce n'est pas une action) ;
#   - le budget par demande (temps, sessions de Goose, commandes) qui borne une demande.
# Ce que ça ne mesure PAS : la qualité des réponses des modèles (c'est le rôle des bancs avec IA et des sessions en vrai).
# Usage : mesure-refonte.ps1 [-Du 2026-11-23] [-Au 2026-11-28] [-Rapport]   (-Rapport : écrit amelioration\rapports\mesure-refonte-<date>.md)
param([string]$Du = '2026-11-23', [string]$Au = '2026-11-28', [switch]$Rapport)
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$projet = Split-Path $PSScriptRoot
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'; $env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_mesure_refonte.json'
$ancien = Get-Location; Push-Location $projet
try { . (Join-Path $projet 'assistant.ps1') *> $null } finally { Pop-Location }
$lignes = @(Get-Content (Join-Path $projet 'amelioration\donnees\parcours.jsonl') -Encoding UTF8 | ForEach-Object { try { $_ | ConvertFrom-Json } catch {} })
$vraies = @($lignes | Where-Object { -not $_.banc -and [string]$_.date -ge $Du -and [string]$_.date -lt $Au })
if (-not $vraies.Count) { Write-Output "Aucune vraie demande entre le $Du et le $Au."; exit 1 }
function Pct([double]$a, [double]$b) { if ($b) { "{0:N0} %" -f (100 * $a / $b) } else { '-' } }
$tot = ($vraies | Measure-Object duree_s -Sum).Sum
$gooseS = 0.0; $relances = 0; $sessionsMax = 0
foreach ($d in $vraies) {
    $g = @($d.etapes | Where-Object { $_.quoi -eq 'goose' }); $sessionsMax = [math]::Max($sessionsMax, $g.Count)
    $relances += @($d.etapes | Where-Object { $_.quoi -eq 'relance' }).Count
}
$longues5 = @($vraies | Where-Object { $_.duree_s -gt 300 }); $longues10 = @($vraies | Where-Object { $_.duree_s -gt 600 })
$juges = @(foreach ($d in $vraies) { foreach ($j in @($d.etapes | Where-Object { $_.quoi -eq 'juge' })) { [pscustomobject]@{ demande = [string]$d.demande; ok = [bool]$j.ok; raison = [string]$j.raison; sans_ia = [bool]$j.sans_ia } } })
$refus = @($juges | Where-Object { -not $_.ok })
# APRÈS : la porte d'entrée sur chaque vraie phrase
$cats = @{}
$parDemande = foreach ($d in $vraies) {
    $qd = Corriger-Dictee ([string]$d.demande)   # comme dans Traiter-Demande : la porte voit la phrase après la correction de dictée
    $p = Porte-Entree $qd
    $cat = if (Est-Question-Qui $qd) { 'qui a répondu' } elseif ($p) { $p.categorie } else { 'action ou tri habituel' }
    $cats[$cat] = 1 + [int]$cats[$cat]
    [pscustomobject]@{ demande = [string]$d.demande; categorie = $cat; duree = [double]$d.duree_s; refus = @($d.etapes | Where-Object { $_.quoi -eq 'juge' -and -not $_.ok }).Count }
}
$refusNonAction = @($parDemande | Where-Object { $_.refus -and $_.categorie -in 'parler', 'savoir', 'qui a répondu' })
$budget = Nouveau-Budget
$s = New-Object System.Collections.ArrayList
function L([string]$t) { [void]$s.Add($t) }
L "# Mesure de la refonte de l'aiguillage ($(Get-Date -Format 'dd/MM/yyyy HH:mm'))"
L ""
L "Vraies demandes de l'utilisateur du $Du au $Au (exclu) : **$($vraies.Count)**, $([math]::Round($tot / 3600, 1)) h en tout."
L ""
L "## Avant (ce qui a vraiment tourné)"
L "- Demandes de plus de 5 min : **$($longues5.Count)** ($([math]::Round(($longues5 | Measure-Object duree_s -Sum).Sum / 3600, 1)) h) ; de plus de 10 min : **$($longues10.Count)** ; la plus longue : $([math]::Round(($vraies | Measure-Object duree_s -Maximum).Maximum / 60)) min."
L "- Relances de Goose : $relances ; jusqu'à $sessionsMax session(s) de Goose notées pour une seule demande (les sessions relancées n'étaient pas toutes notées)."
L "- Juge : $($juges.Count) avis, **$($refus.Count) refus** ($(Pct $refus.Count $juges.Count))."
L "- « Qui a fait quoi » : jamais affiché."
L ""
L "## Après (les mêmes phrases dans le code du jour, sans IA)"
L ("- Porte d'entrée : " + (($cats.GetEnumerator() | Sort-Object Value -Descending | ForEach-Object { "$($_.Key) $($_.Value)" }) -join ' ; ') + ".")
L "- Refus du juge qui portaient sur une phrase qui n'est pas une action : **$($refusNonAction.Count)** avant -> **0** maintenant (une phrase « parler » ou « savoir » n'est plus jugée : verdict « rien à faire » sans IA)."
foreach ($r in $refusNonAction) { L "  - « $(Couper ($r.demande -replace '\s+', ' ') 110) » -> $($r.categorie)" }
L "- Budget par demande : $($budget.temps_s) s, $($budget.sessions) sessions de Goose, $($budget.commandes) commandes ; au-delà : arrêt, bilan honnête, question. Les $($longues10.Count) demandes de plus de 10 min auraient été arrêtées à $([math]::Round($budget.temps_s / 60)) min au plus (mode projet : chaque étape vérifiée s'affiche, budget $((Budget-Projet 1).temps_s) s)."
L "- Relances : une seule par demande (surveillant unique), avec le modèle au-dessus et ce qui a déjà été essayé."
L "- « Qui a fait quoi » : une ligne écrite par le code sous chaque réponse qui a une étape (réponse, outil ou Goose) ; « qui a répondu ? » lu dans le dossier."
L ""
L "## Phrases « parler » et « savoir » repérées par la porte"
foreach ($r in @($parDemande | Where-Object { $_.categorie -in 'parler', 'savoir', 'projet' })) { L "- [$($r.categorie)] « $(Couper ($r.demande -replace '\s+', ' ') 110) » (avant : $([math]::Round($r.duree)) s$(if ($r.refus) { ", $($r.refus) refus du juge" }))" }
$texte = $s -join "`n"
Write-Output $texte
if ($Rapport) {
    $f = Join-Path $projet ("amelioration\rapports\mesure-refonte-" + (Get-Date -Format 'yyyyMMdd_HHmm') + '.md')
    [IO.File]::WriteAllText($f, $texte, (New-Object Text.UTF8Encoding $false)); Write-Output "`nRapport : $f"
}
