# Exemples d'aiguillage FABRIQUÉS et VÉRIFIÉS, pour ré-entraîner le petit modèle (idée n°50, 17/11/2026).
# Problème : il faut quelques centaines de réussites, oOTA n'en avait noté que 4 (parcours.jsonl).
# Méthode (« distillation vérifiée ») :
#   1. un modèle ÉCRIVAIN (qwen3:8b) invente des demandes variées pour chaque fiche et chaque type (simple, recent, expert…) ;
#   2. un modèle VÉRIFICATEUR plus fort (qwen3:14b) les classe avec la VRAIE consigne de l'aiguilleur (Consigne-Classer),
#      sans connaître la réponse attendue : la demande n'est gardée que s'il retombe sur la même fiche et le même type ;
#   3. les demandes trop proches d'une question du banc (banc-essai.json, tests\tri-sans-ia.json) sont écartées :
#      le banc doit rester une mesure honnête du modèle ré-entraîné ;
#   4. la réponse du petit modèle (qwen3.5:4b-32k) est notée aussi : ses ratés sont les exemples qui lui apprendront le plus.
# Sortie : amelioration\donnees\exemples-fabriques.jsonl (une ligne par demande gardée). On peut l'arrêter et le relancer : les groupes
# déjà faits sont sautés.
#   .\fabriquer-exemples.ps1 [-ParGroupe 12] [-Seulement fiche1,fiche2] [-Ecrivain qwen3:8b] [-Verificateur qwen3:14b]
param([int]$ParGroupe = 12, [string[]]$Seulement, [string]$Ecrivain = 'qwen3:8b', [string]$Verificateur = 'qwen3:14b', [string]$Sortie = '')
$ErrorActionPreference = 'Continue'
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$sortie = if ($Sortie) { $Sortie } else { Join-Path $ici 'donnees\exemples-fabriques.jsonl' }
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_fabriquer_exemples.json'
$retour = Get-Location
. (Join-Path $projet 'assistant.ps1')
Set-Location $retour

# --- Groupes : chaque fiche (type action) + les types sans fiche --------------------------------------------
$liste = @(Fiches)
$consigne = Consigne-Classer $liste
$groupes = @()
foreach ($f in $liste) { $groupes += [pscustomobject]@{ id = $f.Nom; type = 'action'; fiche = $f.Nom; sujet = 'aucun'; quoi = "des demandes que traite la fiche « $($f.Nom) » d'un assistant sur un PC Windows : $($f.Description)" } }
$groupes += @(
    [pscustomobject]@{ id = 'type-simple'; type = 'simple'; fiche = 'aucune'; sujet = 'aucun'; quoi = "des petites demandes de discussion : salutation, remerciement, blague, définition d'un mot courant, calcul simple, traduction d'une phrase, question de culture générale très connue, question sur l'assistant lui-même (qui es-tu, que sais-tu faire)" }
    [pscustomobject]@{ id = 'type-recent'; type = 'recent'; fiche = 'aucune'; sujet = 'aucun'; quoi = "des questions qui demandent une information récente ou en ligne : actualité, météo, prix d'un produit, score d'un match, horaires, dernière version d'un logiciel, événement daté, « cherche sur internet »" }
    [pscustomobject]@{ id = 'type-expert-code'; type = 'expert'; fiche = 'aucune'; sujet = 'code'; quoi = "des demandes de programmation qui ne touchent pas aux fichiers du PC : écrire une fonction, expliquer une erreur de programme collée dans le message, corriger un bout de code, choisir un algorithme" }
    [pscustomobject]@{ id = 'type-expert-maths'; type = 'expert'; fiche = 'aucune'; sujet = 'maths'; quoi = "des problèmes de maths ou de logique à résoudre pas à pas : équations, pourcentages compliqués, probabilités, énigmes logiques, problèmes de trains ou de robinets" }
    [pscustomobject]@{ id = 'type-expert-redaction'; type = 'expert'; fiche = 'aucune'; sujet = 'redaction'; quoi = "des demandes de rédaction : écrire une lettre, un mail, une candidature, un discours, résumer un long texte collé, reformuler un paragraphe entier" }
    [pscustomobject]@{ id = 'type-expert-explication'; type = 'expert'; fiche = 'aucune'; sujet = 'explication'; quoi = "des demandes d'explication approfondie ou d'avis argumenté : comparer deux technologies, expliquer un phénomène scientifique en détail, faire un plan, une stratégie, peser le pour et le contre d'un sujet général" }
    [pscustomobject]@{ id = 'type-important'; type = 'important'; fiche = 'aucune'; sujet = 'aucun'; quoi = "des vrais choix PERSONNELS que l'utilisateur doit faire pour sa propre vie : « j'hésite entre deux offres d'emploi », « je dois choisir entre déménager ou rester », « que ferais-tu à ma place ? »" }
    [pscustomobject]@{ id = 'type-action-fichiers'; type = 'action'; fiche = 'aucune'; sujet = 'aucun'; quoi = "des demandes d'agir sur un fichier ou un dossier précis du PC : renommer, copier, déplacer, créer ou supprimer un fichier ou un dossier (pas ranger tout un dossier, pas chercher des doublons)" }
)
if ($Seulement) { $groupes = @($groupes | Where-Object { $_.id -in $Seulement }) }

# --- Questions du banc : à ne pas reproduire ----------------------------------------------------------------
$banc = @()
try { $banc += @((Get-Content (Join-Path $ici 'banc-essai.json') -Raw -Encoding UTF8 | ConvertFrom-Json).aiguillage | ForEach-Object { $_.q }) } catch {}
try { $banc += @(([IO.File]::ReadAllText((Join-Path $projet 'tests\tri-sans-ia.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json) | ForEach-Object { $_.q }) } catch {}
$motsBanc = @($banc | ForEach-Object { , @(Mots-Cles $_) })
function Proche-Du-Banc([string]$q) {
    $m = @(Mots-Cles $q); if (-not $m.Count) { return $false }
    foreach ($b in $motsBanc) {
        if (-not $b.Count) { continue }
        $communs = @($m | Where-Object { $b -contains $_ }).Count
        $union = @($m + $b | Select-Object -Unique).Count
        if ($union -and ($communs / $union) -ge 0.6) { return $true }
    }
    $false
}

$schemaClasser = @{ type = 'object'; required = @('type','sujet','complexe','documents','fiche');
    properties = @{ type = @{ type = 'string'; enum = @('simple','recent','expert','important','action') };
                    sujet = @{ type = 'string'; enum = @('aucun','code','maths','redaction','explication') };
                    complexe = @{ type = 'boolean' }; documents = @{ type = 'boolean' };
                    fiche = @{ type = 'string'; enum = @(@('aucune') + @($liste.Nom)) } } }
function Classer-Avec([string]$modele, [string]$q) {
    try {
        $r = Envoyer @{ model = $modele; stream = $false; think = $false; format = $schemaClasser
            messages = @(@{ role = 'system'; content = $consigne }, @{ role = 'user'; content = $q })
            options = @{ num_ctx = 8192; temperature = 0; num_predict = 100 } } 600
        return ($r.message.content | ConvertFrom-Json)
    } catch { return $null }
}
function Inventer($g) {
    $sys = "Tu écris des exemples de demandes pour entraîner un assistant vocal et écrit français sur un PC Windows. Réponds en JSON."
    $u = @"
Écris $ParGroupe demandes DIFFÉRENTES qu'un utilisateur français taperait à son assistant : $($g.quoi).
Varie vraiment : ordres et questions, tutoiement, phrases très courtes (3 mots) et plus longues, langage parlé ; 2 demandes avec des fautes d'orthographe courantes (sans accents, « sa » pour « ça »…). Chaque demande doit se suffire à elle-même.
Pas de vrais noms de personnes, pas d'adresses ni de mots de passe. N'écris pas le nom de la fiche ni de l'outil.
"@
    try {
        $r = Envoyer @{ model = $Ecrivain; stream = $false; think = $false
            format = @{ type = 'object'; required = @('demandes'); properties = @{ demandes = @{ type = 'array'; items = @{ type = 'string' } } } }
            messages = @(@{ role = 'system'; content = $sys }, @{ role = 'user'; content = $u })
            options = @{ num_ctx = 4096; temperature = 0.9; num_predict = 1200 } } 900
        return @(($r.message.content | ConvertFrom-Json).demandes | Where-Object { $_ -and $_.Trim().Length -ge 3 } | ForEach-Object { $_.Trim() } | Select-Object -Unique)
    } catch { return @() }
}

# --- Trois étapes, UN modèle par étape ----------------------------------------------------------------------
# Mesuré le 17/11 : passer du 8B au 14B puis au 4B à CHAQUE demande = un chargement à chaque fois (décharger le 14B : ~110 s).
# Chaque étape passe donc sur toutes les demandes avec le même modèle (la consigne reste en mémoire d'Ollama).
# Le brouillon (une ligne par demande, enrichie à chaque étape) permet de reprendre où on s'est arrêté.
$brouillon = [IO.Path]::ChangeExtension($sortie, '.brouillon.json')
$enc = New-Object Text.UTF8Encoding $false
$items = New-Object System.Collections.ArrayList
if (Test-Path $brouillon) { foreach ($x in @([IO.File]::ReadAllText($brouillon, [Text.Encoding]::UTF8) | ConvertFrom-Json)) { [void]$items.Add($x) } }
function Sauver-Brouillon { [IO.File]::WriteAllText($brouillon, (ConvertTo-Json @($items) -Depth 4), $enc) }
$faits = @{}
if (Test-Path $sortie) { Get-Content $sortie -Encoding UTF8 | ForEach-Object { try { $faits[($_ | ConvertFrom-Json).groupe] = 1 } catch {} } }
$groupes = @($groupes | Where-Object { -not $faits.ContainsKey($_.id) })
$chrono = [Diagnostics.Stopwatch]::StartNew()

Write-Host "1/3 : $Ecrivain invente les demandes ($($groupes.Count) groupes)" -ForegroundColor Cyan
foreach ($g in $groupes) {
    if (@($items | Where-Object { $_.groupe -eq $g.id }).Count) { continue }
    $n = 0
    foreach ($q in Inventer $g) {
        if (@($items | Where-Object { $_.demande -eq $q }).Count) { continue }
        [void]$items.Add([pscustomobject]@{ groupe = $g.id; demande = $q; type = $g.type; fiche = $g.fiche; sujet = $g.sujet
            banc = (Proche-Du-Banc $q); verif = $null; rapide = $null; complexe = $false; documents = $false }); $n++
    }
    if (-not $n) { [void]$items.Add([pscustomobject]@{ groupe = $g.id; demande = ''; vide = $true }) }   # groupe noté fait
    Sauver-Brouillon
    Write-Host ("  {0,-34} {1,2} demandes  ({2:N0} min)" -f $g.id, $n, $chrono.Elapsed.TotalMinutes)
}
$ids = @($groupes | ForEach-Object { $_.id })
$aFaire = @($items | Where-Object { $_.groupe -in $ids -and $_.demande -and -not $_.banc })

Write-Host "2/3 : $Verificateur vérifie avec la vraie consigne de l'aiguilleur ($(@($aFaire | Where-Object { -not $_.verif }).Count) demandes)" -ForegroundColor Cyan
$i = 0
foreach ($it in $aFaire) {
    if ($it.verif) { continue }
    $v = Classer-Avec $Verificateur $it.demande
    $it.verif = if ($v) { "$($v.type)/$($v.fiche)/$(if ($v.type -eq 'expert') { $v.sujet } else { 'aucun' })" } else { 'erreur' }
    if ($v) { $it.complexe = [bool]$v.complexe; $it.documents = [bool]$v.documents }
    Sauver-Brouillon
    if ((++$i % 20) -eq 0) { Write-Host ("  {0} vérifiées ({1:N0} min)" -f $i, $chrono.Elapsed.TotalMinutes) }
}
function Attendu($it) { "$($it.type)/$($it.fiche)/$($it.sujet)" }
$valides = @($aFaire | Where-Object { $_.verif -eq (Attendu $_) })

Write-Host "3/3 : $modeleRapide (le petit modèle) classe les $($valides.Count) demandes gardées" -ForegroundColor Cyan
foreach ($it in $valides) {
    if ($it.rapide) { continue }
    $p = Classer-Avec $modeleRapide $it.demande
    $it.rapide = if ($p) { "$($p.type)/$($p.fiche)/$(if ($p.type -eq 'expert') { $p.sujet } else { 'aucun' })" } else { 'erreur' }
    Sauver-Brouillon
}

# --- Écriture du résultat (par groupe complet) -------------------------------------------------------------
$lignes = foreach ($g in $groupes) {
    $gi = @($items | Where-Object { $_.groupe -eq $g.id })
    $ok = @($gi | Where-Object { $_.demande -and -not $_.banc -and $_.verif -eq (Attendu $_) })
    foreach ($it in $ok) {
        [pscustomobject][ordered]@{ sorte = 'aiguillage'; source = 'fabrique'; groupe = $g.id; demande = $it.demande
            type = $it.type; fiche = $it.fiche; sujet = $it.sujet; complexe = $it.complexe; documents = $it.documents
            ecrivain = $Ecrivain; verificateur = $Verificateur; rapide = $it.rapide; rapide_ok = ($it.rapide -eq (Attendu $it))
            date = (Get-Date).ToString('s') } | ConvertTo-Json -Compress
    }
    if (-not $ok.Count) { [pscustomobject]@{ sorte = 'vide'; groupe = $g.id; date = (Get-Date).ToString('s') } | ConvertTo-Json -Compress }
    $refus = @($gi | Where-Object { $_.demande -and -not $_.banc -and $_.verif -ne (Attendu $_) })
    Write-Host ("  {0,-34} gardées {1,2}, refusées {2,2}, proches du banc {3}" -f $g.id, $ok.Count, $refus.Count, @($gi | Where-Object { $_.banc }).Count)
    foreach ($r in $refus | Select-Object -First 2) { Write-Host "    refusée : $($r.demande) -> $($r.verif)" -ForegroundColor DarkYellow }
}
if ($lignes) { [IO.File]::AppendAllText($sortie, ((@($lignes) -join "`n") + "`n"), $enc) }
$tous = @($items | Where-Object { $_.groupe -in $ids -and $_.demande })
$gardees = @($tous | Where-Object { -not $_.banc -and $_.verif -eq (Attendu $_) })
Write-Host ("`nBILAN : inventées {0}, proches du banc {1}, refusées par le vérificateur {2}, GARDÉES {3} (dont {4} ratées par le petit modèle) en {5:N0} min" -f `
    $tous.Count, @($tous | Where-Object { $_.banc }).Count, ($tous.Count - @($tous | Where-Object { $_.banc }).Count - $gardees.Count), $gardees.Count,
    @($gardees | Where-Object { $_.rapide -ne (Attendu $_) }).Count, $chrono.Elapsed.TotalMinutes)
Remove-Item $brouillon -ErrorAction SilentlyContinue
