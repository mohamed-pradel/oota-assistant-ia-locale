# Exemples d'aiguillage de SUITES DE CONVERSATION, fabriqués et vérifiés (idée n°50, piste 2, 19/11/2026).
# Pourquoi : le modèle de la séance 1 n'avait appris que des demandes isolées. Or dans oOTA, Classer reçoit
# « Demande précédente : « … » (traitée en type X). Nouvelle demande : … » dès qu'il y a eu un échange : ce format n'avait
# jamais été vu à l'entraînement, et le modèle perdait le fil (banc des conversations 5/7 au lieu de 7/7).
# Méthode (même « distillation vérifiée » que fabriquer-exemples.ps1) :
#   1. qwen3:8b invente des PAIRES (première demande, suite) : des suites qui continuent le sujet (« et en Espagne ? »,
#      « et divisé par 2 ? », « refais-le plus court ») et des suites qui changent complètement de sujet ;
#   2. qwen3:14b classe la première demande seule (elle doit retomber sur le type du groupe), puis la suite AVEC le
#      contexte exact de Classer. Gardée seulement si :
#        - même sujet : la suite garde le type (et la fiche, le sujet d'expert) de la première ;
#        - changement de sujet : la classe de la suite avec contexte = sa classe sans contexte (le contexte ne doit pas l'entraîner) ;
#   3. le petit modèle (qwen3.5:4b-32k) classe aussi la suite, avec le même contexte : ses ratés sont notés (rapide_ok).
# Sortie : donnees\exemples-fabriques-suites.jsonl (lu par entrainer-aiguilleur.py preparer avec les autres exemples).
#   .\fabriquer-suites.ps1 [-ParGroupe 10] [-Seulement suite-simple,suite-recent]
param([int]$ParGroupe = 10, [string[]]$Seulement, [string]$Ecrivain = 'qwen3:8b', [string]$Verificateur = 'qwen3:14b', [string]$Sortie = '')
$ErrorActionPreference = 'Continue'
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$sortie = if ($Sortie) { $Sortie } else { Join-Path $ici 'donnees\exemples-fabriques-suites.jsonl' }
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_fabriquer_suites.json'
$retour = Get-Location
. (Join-Path $projet 'assistant.ps1')
Set-Location $retour
if ($Seulement) { $Seulement = @($Seulement -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }

$liste = @(Fiches)
$consigne = Consigne-Classer $liste
# Quelques fiches très utilisées pour les suites d'actions (le reste des fiches est couvert par les demandes isolées)
$fichesSuites = @('mesurer-fichiers', 'ranger-photos', 'installer-logiciel-verifie', 'enqueter-sur-le-pc', 'parametres-windows') | Where-Object { $_ -in $liste.Nom }
$groupes = @(
    [pscustomobject]@{ id = 'suite-simple'; type = 'simple'; fiche = 'aucune'; sujet = 'aucun'; quoi = "une petite question de culture générale, une définition, un calcul simple ou une traduction" }
    [pscustomobject]@{ id = 'suite-recent'; type = 'recent'; fiche = 'aucune'; sujet = 'aucun'; quoi = "une question qui demande une info récente ou en ligne (météo, prix, score, actualité, dernière version)" }
    [pscustomobject]@{ id = 'suite-expert-code'; type = 'expert'; fiche = 'aucune'; sujet = 'code'; quoi = "une demande d'écrire ou de corriger un petit programme (sans toucher aux fichiers du PC)" }
    [pscustomobject]@{ id = 'suite-expert-maths'; type = 'expert'; fiche = 'aucune'; sujet = 'maths'; quoi = "un problème de maths ou de logique à résoudre pas à pas" }
    [pscustomobject]@{ id = 'suite-expert-redaction'; type = 'expert'; fiche = 'aucune'; sujet = 'redaction'; quoi = "une demande d'écrire une lettre, un mail ou un texte" }
    [pscustomobject]@{ id = 'suite-expert-explication'; type = 'expert'; fiche = 'aucune'; sujet = 'explication'; quoi = "une demande d'explication approfondie ou de comparaison argumentée" }
)
foreach ($f in $fichesSuites) { $d = ($liste | Where-Object Nom -eq $f).Description; $groupes += [pscustomobject]@{ id = "suite-$f"; type = 'action'; fiche = $f; sujet = 'aucun'; quoi = "une demande d'agir sur le PC Windows que traite la fiche « $f » : $d" } }
if ($Seulement) { $groupes = @($groupes | Where-Object { $_.id -in $Seulement }) }

$schemaClasser = @{ type = 'object'; required = @('type','sujet','complexe','documents','fiche');
    properties = @{ type = @{ type = 'string'; enum = @('simple','recent','expert','important','action') };
                    sujet = @{ type = 'string'; enum = @('aucun','code','maths','redaction','explication') };
                    complexe = @{ type = 'boolean' }; documents = @{ type = 'boolean' };
                    fiche = @{ type = 'string'; enum = @(@('aucune') + @($liste.Nom)) } } }
# Même texte que Classer (assistant.ps1) quand il y a eu un échange avant
function Contexte-Suite([string]$precedente, [string]$typePrec, [string]$q) { "Demande précédente : « $precedente » (traitée en type $typePrec).`n`nNouvelle demande : $q" }
function Classer-Avec([string]$modele, [string]$contenu) {
    try {
        $r = Envoyer @{ model = $modele; stream = $false; think = $false; format = $schemaClasser
            messages = @(@{ role = 'system'; content = $consigne }, @{ role = 'user'; content = $contenu })
            options = @{ num_ctx = 8192; temperature = 0; num_predict = 100 } } 600
        return ($r.message.content | ConvertFrom-Json)
    } catch { return $null }
}
function Cle($v) { if (-not $v) { return 'erreur' }; "$($v.type)/$($v.fiche)/$(if ($v.type -eq 'expert') { $v.sujet } else { 'aucun' })" }
function Inventer($g) {
    $sys = "Tu écris des exemples de petites conversations entre un utilisateur français et son assistant sur un PC Windows. Réponds en JSON."
    $u = @"
Écris $ParGroupe PAIRES DIFFÉRENTES. premiere = $($g.quoi). suite = ce que l'utilisateur écrit JUSTE APRÈS la réponse de l'assistant.
- Pour $([math]::Ceiling($ParGroupe * 0.7)) paires, meme_sujet = true : la suite CONTINUE la même chose, souvent très courte et sans répéter le sujet (« et en Espagne ? », « et divisé par 2 ? », « refais-le plus court », « et dans mes documents ? », « pourquoi ? », « tu peux détailler ? », « y a pas que ça »).
- Pour les autres, meme_sujet = false : la suite parle d'autre chose, sans aucun lien (une autre question ou une autre demande, complète).
Langage parlé, tutoiement, quelques fautes d'orthographe courantes. Pas de vrais noms de personnes, pas d'adresses ni de mots de passe.
"@
    try {
        $r = Envoyer @{ model = $Ecrivain; stream = $false; think = $false
            format = @{ type = 'object'; required = @('paires'); properties = @{ paires = @{ type = 'array'; items = @{ type = 'object'; required = @('premiere', 'suite', 'meme_sujet')
                properties = @{ premiere = @{ type = 'string' }; suite = @{ type = 'string' }; meme_sujet = @{ type = 'boolean' } } } } } }
            messages = @(@{ role = 'system'; content = $sys }, @{ role = 'user'; content = $u })
            options = @{ num_ctx = 4096; temperature = 0.9; num_predict = 1800 } } 900
        return @(($r.message.content | ConvertFrom-Json).paires | Where-Object { $_.premiere -and $_.suite -and $_.suite.Trim().Length -ge 2 })
    } catch { return @() }
}

# --- Trois étapes, UN modèle par étape (changer de modèle à chaque demande = un rechargement à chaque fois) -------------
$brouillon = [IO.Path]::ChangeExtension($sortie, '.brouillon.json')
$enc = New-Object Text.UTF8Encoding $false
$items = New-Object System.Collections.ArrayList
if (Test-Path $brouillon) { foreach ($x in @([IO.File]::ReadAllText($brouillon, [Text.Encoding]::UTF8) | ConvertFrom-Json)) { [void]$items.Add($x) } }
function Sauver-Brouillon { [IO.File]::WriteAllText($brouillon, (ConvertTo-Json @($items) -Depth 4), $enc) }
$faits = @{}
if (Test-Path $sortie) { Get-Content $sortie -Encoding UTF8 | ForEach-Object { try { $faits[($_ | ConvertFrom-Json).groupe] = 1 } catch {} } }
$groupes = @($groupes | Where-Object { -not $faits.ContainsKey($_.id) })
$chrono = [Diagnostics.Stopwatch]::StartNew()

Write-Host "1/3 : $Ecrivain invente les paires ($($groupes.Count) groupes)" -ForegroundColor Cyan
foreach ($g in $groupes) {
    if (@($items | Where-Object { $_.groupe -eq $g.id }).Count) { continue }
    $n = 0
    foreach ($p in Inventer $g) {
        [void]$items.Add([pscustomobject]@{ groupe = $g.id; precedente = $p.premiere.Trim(); demande = $p.suite.Trim(); meme_sujet = [bool]$p.meme_sujet
            attendu_prec = "$($g.type)/$($g.fiche)/$($g.sujet)"; prec = $null; seule = $null; avec = $null; rapide = $null; complexe = $false; documents = $false }); $n++
    }
    if (-not $n) { [void]$items.Add([pscustomobject]@{ groupe = $g.id; demande = ''; vide = $true }) }
    Sauver-Brouillon
    Write-Host ("  {0,-34} {1,2} paires  ({2:N0} min)" -f $g.id, $n, $chrono.Elapsed.TotalMinutes)
}
$ids = @($groupes | ForEach-Object { $_.id })
$aFaire = @($items | Where-Object { $_.groupe -in $ids -and $_.demande })

Write-Host "2/3 : $Verificateur classe la première demande, puis la suite seule et avec le contexte ($($aFaire.Count) paires)" -ForegroundColor Cyan
$i = 0
foreach ($it in $aFaire) {
    if ($it.avec) { continue }
    $it.prec = Cle (Classer-Avec $Verificateur $it.precedente)
    if ($it.prec -eq $it.attendu_prec) {
        $typePrec = ($it.prec -split '/')[0]
        if (-not $it.meme_sujet) { $it.seule = Cle (Classer-Avec $Verificateur $it.demande) }
        $v = Classer-Avec $Verificateur (Contexte-Suite $it.precedente $typePrec $it.demande)
        $it.avec = Cle $v
        if ($v) { $it.complexe = [bool]$v.complexe; $it.documents = [bool]$v.documents }
    } else { $it.avec = 'premiere-refusee' }
    Sauver-Brouillon
    if ((++$i % 20) -eq 0) { Write-Host ("  {0} paires vérifiées ({1:N0} min)" -f $i, $chrono.Elapsed.TotalMinutes) }
}
# la classe attendue pour la suite : celle de la première (même sujet) ou la sienne propre (autre sujet)
function Attendu($it) { if ($it.meme_sujet) { $it.prec } else { $it.seule } }
function Gardee($it) { $it.demande -and $it.prec -eq $it.attendu_prec -and $it.avec -and $it.avec -eq (Attendu $it) }
$valides = @($aFaire | Where-Object { Gardee $_ })

Write-Host "3/3 : $modeleRapide (le petit modèle) classe les $($valides.Count) suites gardées, avec le contexte" -ForegroundColor Cyan
foreach ($it in $valides) {
    if ($it.rapide) { continue }
    $it.rapide = Cle (Classer-Avec $modeleRapide (Contexte-Suite $it.precedente (($it.prec -split '/')[0]) $it.demande))
    Sauver-Brouillon
}

$lignes = foreach ($g in $groupes) {
    $gi = @($items | Where-Object { $_.groupe -eq $g.id -and $_.demande })
    $ok = @($gi | Where-Object { Gardee $_ })
    foreach ($it in $ok) {
        $a = (Attendu $it) -split '/'
        [pscustomobject][ordered]@{ sorte = 'aiguillage'; source = 'suite'; groupe = $g.id; precedente = $it.precedente; precedente_type = ($it.prec -split '/')[0]
            demande = $it.demande; meme_sujet = $it.meme_sujet; type = $a[0]; fiche = $a[1]; sujet = $a[2]; complexe = $it.complexe; documents = $it.documents
            ecrivain = $Ecrivain; verificateur = $Verificateur; rapide = $it.rapide; rapide_ok = ($it.rapide -eq (Attendu $it))
            date = (Get-Date).ToString('s') } | ConvertTo-Json -Compress
    }
    if (-not $ok.Count) { [pscustomobject]@{ sorte = 'vide'; groupe = $g.id; date = (Get-Date).ToString('s') } | ConvertTo-Json -Compress }
    Write-Host ("  {0,-34} gardées {1,2} sur {2} (même sujet {3})" -f $g.id, $ok.Count, $gi.Count, @($ok | Where-Object meme_sujet).Count)
    foreach ($r in @($gi | Where-Object { -not (Gardee $_) }) | Select-Object -First 2) { Write-Host "    refusée : « $($r.precedente) » -> « $($r.demande) » : $($r.prec) / $($r.avec)" -ForegroundColor DarkYellow }
}
if ($lignes) { [IO.File]::AppendAllText($sortie, ((@($lignes) -join "`n") + "`n"), $enc) }
$tous = @($items | Where-Object { $_.groupe -in $ids -and $_.demande })
$gardees = @($tous | Where-Object { Gardee $_ })
Write-Host ("`nBILAN : paires inventées {0}, GARDÉES {1} (dont {2} ratées par le petit modèle) en {3:N0} min" -f $tous.Count, $gardees.Count,
    @($gardees | Where-Object { $_.rapide -ne (Attendu $_) }).Count, $chrono.Elapsed.TotalMinutes)
Remove-Item $brouillon -ErrorAction SilentlyContinue
