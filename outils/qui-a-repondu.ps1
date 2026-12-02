# Outil qui_a_repondu (refonte de l'aiguillage, étape B, 28/11/2026) : dit QUI a traité la ou les dernières demandes
# (outil, code, Goose et son modèle, juge, relances), lu dans le dossier de demande écrit par le code (parcours.jsonl).
# Pourquoi : Goose, à qui on demandait quel modèle avait répondu, l'a inventé. Cette information se lit, elle ne se devine pas.
# Lecture seule. Ex. : powershell -File qui-a-repondu.ps1            (la dernière demande)
#                      powershell -File qui-a-repondu.ps1 -Combien 3 (les trois dernières)
param([int]$Combien = 1, [string]$Fichier = '')
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$racine = Split-Path $PSScriptRoot
. (Join-Path $racine 'modules\dossier.ps1')
if (-not $Fichier) { $Fichier = Join-Path $racine 'amelioration\donnees\parcours.jsonl' }
$ds = @(Lire-Derniers-Dossiers $Fichier ([math]::Max(1, $Combien)))
if (-not $ds.Count) { Write-Output "AUCUNE DEMANDE NOTÉE : le dossier des demandes ($Fichier) est vide ou absent."; exit 0 }
foreach ($d in $ds) { Write-Output (Detail-Qui $d); Write-Output '' }
