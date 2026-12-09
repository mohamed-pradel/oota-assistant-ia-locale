# Module « surveillant » d'oOTA (refonte de l'aiguillage, étapes C, D et I, 28/11/2026) : le budget de chaque demande et la
# décision unique de relancer Goose (au plus une fois, modèle au-dessus, avec ce qui a déjà été essayé). Chargé par assistant.ps1.
# --- Budget global par demande (refonte, étape C, 28/11/2026) ---------------------------------------------------------------
# Mesuré du 23 au 27/11 : 11 demandes de plus de 5 min (jusqu'à 43 min), 7 sortes de relance sans limite commune. Chaque
# demande a maintenant un budget (temps, sessions de Goose, commandes) ; une fois atteint, oOTA s'arrête, dit honnêtement où
# elle en est (Bilan-Partiel) et demande à l'utilisateur comment continuer, au lieu de relancer encore.
# Réglable : OOTA_BUDGET_S (480 s), OOTA_BUDGET_SESSIONS (4), OOTA_BUDGET_COMMANDES (60). Une tâche reprise (« continue ») repart avec un budget neuf.
function Nouveau-Budget {
    $lire = { param($v, $defaut) $n = 0; if ([int]::TryParse([string]$v, [ref]$n) -and $n -gt 0) { $n } else { $defaut } }
    [ordered]@{ temps_s = (& $lire $env:OOTA_BUDGET_S 480); sessions = (& $lire $env:OOTA_BUDGET_SESSIONS 4); commandes = (& $lire $env:OOTA_BUDGET_COMMANDES 60) }
}
function Budget-Restant {
    $d = $script:parcours; if (-not $d -or -not $d.budget) { return $null }
    [pscustomobject]@{ s = [double]$d.budget.temps_s - $script:chronoParcours.Elapsed.TotalSeconds; sessions = [int]$d.budget.sessions - [int]$d.goose_sessions; commandes = [int]$d.budget.commandes - [int]$d.goose_commandes }
}
# '' tant qu'il reste de quoi travailler, sinon la raison de l'arrêt (dite telle quelle à l'utilisateur). Sous 30 s restantes, une
# nouvelle session de Goose ne servirait à rien (il lui faut déjà ~20 s pour démarrer et lire la fiche).
function Budget-Depasse {
    $r = Budget-Restant; if (-not $r) { return '' }
    $b = $script:parcours.budget
    if ($r.s -lt 30) { return "j'ai passé $([int]$script:chronoParcours.Elapsed.TotalSeconds) s sur cette demande (limite : $($b.temps_s) s)" }
    if ($r.sessions -le 0) { return "j'ai déjà lancé Goose $($script:parcours.goose_sessions) fois pour cette demande (limite : $($b.sessions))" }
    if ($r.commandes -le 0) { return "Goose a déjà lancé $($script:parcours.goose_commandes) commandes pour cette demande (limite : $($b.commandes))" }
    ''
}
# Les commandes (et leurs résultats) de toutes les sessions de Goose de la demande, pour le bilan honnête
function Resultats-Du-Dossier {
    $d = $script:parcours; if (-not $d) { return @() }
    @(foreach ($e in @($d.etapes | Where-Object { $_.quoi -eq 'goose' })) { foreach ($c in @($e.commandes)) { $p = ([string]$c) -split '\|', 3; if ($p.Count -ge 2 -and $p[0] -notmatch 'load_skill|todo') { if ($p[0] -match 'carnet_commandes') { "Aide consultée (rien n'a été exécuté sur le PC) : $($p[1])" } else { "Commande : $($p[1].Replace('¦', '|'))`nRésultat : $(if ($p.Count -ge 3) { $p[2] })" } } } })
}
function Arreter-Budget([string]$q, [string]$raison, [string]$Fiche = 'aucune', [string]$PourHistorique = '', $resultats = @()) {
    Write-Host "`n  ⏸ oOTA : je m'arrête pour cette demande : $raison." -ForegroundColor Yellow
    Etape-Parcours 'budget' @{ raison = $raison; verdict = 'arrêt' }
    Noter-Incident "budget de la demande atteint : $raison"
    $tous = @(@(Resultats-Du-Dossier) + @($resultats) | Where-Object { $_ } | Select-Object -Unique)
    $bilan = if ($tous.Count) { Bilan-Partiel $q $tous } else { "je n'ai encore rien obtenu de concret pour cette demande." }
    $bilan = Ajouter-Capitaine (Tutoyer ([string]$bilan))
    $rep = "$bilan`n`n(Je préfère m'arrêter et te le dire plutôt que de tourner encore : $raison. Dis « continue » pour que je reprenne là où j'en suis, ou dis-moi comment tu veux que je m'y prenne autrement.)"
    Write-Host ""; Afficher-Texte $rep
    $pourHisto = if ($PourHistorique) { $PourHistorique } else { Sans-Annexes $q }
    if ($pourHisto -match '^TÂCHE EN COURS' -and $script:tache) { $pourHisto = [string]$script:tache.objectif }
    # « continue » doit reprendre CE travail : une tâche le garde (objectif, dernier compte rendu), avec un budget neuf à la demande suivante
    if (-not (Tache-Active)) { Demarrer-Tache $pourHisto $Fiche }
    Noter-Etape-Tache $bilan @($tous)
    [void]$historique.Add(@{ role = 'user'; content = $pourHisto }); [void]$historique.Add(@{ role = 'assistant'; content = (Couper $rep 1500); source = 'pc' })
    Noter $pourHisto 'budget-atteint' $rep
}
# 14/11/2026 : les filets de fin de Goose (lieu introuvable, fichiers annoncés, promesse) se relançaient en chaîne : 3 sessions Goose
# pour une seule demande. Une demande = au plus UNE relance, quelle qu'en soit la raison.
function Deja-Relance { [bool]($script:relanceLieu -or $script:relanceAnnonce -or $script:relancePromesse -or $script:relanceMesure -or $script:relanceJuge) }
# --- Un seul surveillant de relance (refonte, étape D, 28/11/2026) ---------------------------------------------------------
# Avant : 7 sortes de relance (lieu, annonces, promesse, preuve, chiffres, constat, juge) + 3 suites de tâche + l'escalade, chacune
# avec son drapeau, sans limite commune ; chaque relance repartait d'une session vide et refaisait le même travail (relances = 55 %
# du temps, mesuré du 23 au 27/11). Maintenant les contrôles de fin ne font que PROPOSER une raison ; une seule décision
# (Peut-Relancer) accorde au plus UNE relance par demande, avec le modèle au-dessus, et la nouvelle session reçoit ce qui a déjà
# été essayé (Deja-Essaye). Les suites d'une tâche confiée (feu vert) restent possibles jusqu'à 3, dans la limite du budget (étape C).
function Nb-Relances {
    if (-not $script:parcours) { return [int](Deja-Relance) }
    # 28/11 (session en vrai) : la suite automatique d'une tâche compte comme LA relance (le plan le demandait : « les relances +
    # autoSuites fusionnées ») ; laissée à part, elle s'ajoutait : 3 sessions, 523 s, et un rappel créé au lieu d'être supprimé.
    # Les longs travaux passent par le mode projet (une étape à la fois, chacune prouvée), pas par des suites en chaîne.
    @($script:parcours.etapes | Where-Object { $_.quoi -eq 'relance' }).Count
}
function Peut-Relancer([string]$type) {
    if ($script:modeProjet) { return $false }   # étape G : en mode projet, c'est la preuve de l'étape qui décide de refaire (Executer-Projet)
    (Nb-Relances) -lt 1 -and -not (Deja-Relance) -and -not (Budget-Depasse)
}
# 4B -> 8B -> 14B (le 14B seulement s'il est installé et s'il reste au moins 4 min de budget : sur 6 Go il tourne à ~2 mots/s)
function Modele-Au-Dessus([string]$m) {
    # 05/12/2026 (l'utilisateur : « je suis sur un libre petit modèle, je fais passe au-dessus -> il passe au modèle LIBRE au-dessus ») :
    # sur la piste libre (modèles passés par Heretic), on monte en RESTANT libre. 4B libre -> 8B libre ($modele8b s'il est libre).
    # Il n'y a pas de 14B libre : arrivé au 8B libre (sommet de la piste), on y reste au lieu de retomber sur un modèle censuré.
    if ($m -match 'libre') {
        if ($m -match '4b') { if ($modele8b -match 'libre') { return $modele8b } }   # sinon (pas de 8B libre) : on retombe sur l'échelle normale plus bas
        else { return $m }
    }
    if ($m -eq $modeleRapide -or ($m -match '4b' -and $m -notmatch '14b')) { return $modeleExpert }
    if ($m -eq $modeleExpert -or $m -match '(^|[:-])8b') {
        $r = Budget-Restant; if ($r -and $r.s -lt 240) { return $m }
        $i = @(Modeles-Installes); if (-not $i.Count -or $i -contains 'qwen3:14b' -or $i -contains 'qwen3:14b:latest') { return 'qwen3:14b' }
    }
    return $m
}
# Ce que Goose a déjà lancé dans la demande (toutes sessions), court, pour qu'une relance ne refasse pas le même chemin
function Deja-Essaye([int]$max = 8) {
    $l = @(Resultats-Du-Dossier | ForEach-Object {
        $c = ([regex]::Match($_, '(?m)^Commande : (.*)$').Groups[1].Value -replace '\s+', ' ').Trim()
        $r = ((([regex]::Match($_, '(?s)Résultat : (.*)$').Groups[1].Value) -split "`n" | Where-Object { $_.Trim() } | Select-Object -First 1) -as [string])
        if ($c) { "- $(Couper $c 140) -> $(if ($r) { Couper $r.Trim() 100 } else { '(rien affiché)' })" } } | Select-Object -Unique)
    ($l | Select-Object -Last $max) -join "`n"
}
# La relance accordée : une ligne pour l'utilisateur, une étape dans le dossier, et Goose relancé avec le modèle au-dessus
function Relancer-Goose([string]$consigne, $r, [string]$modeleAvant, [string]$Fiche = 'aucune', [string]$PourHistorique = '') {
    $sup = Modele-Au-Dessus $modeleAvant
    Write-Host "`n  ⚠ $($r.message)$(if ($sup -ne $modeleAvant) { " (avec $sup)" })" -ForegroundColor Yellow
    if ($r.incident) { Noter-Incident $r.incident }
    $deja = Deja-Essaye
    if ($deja -and $r.type -ne 'lieu') { $consigne += "`n(Déjà fait dans cette demande, ne le refais pas à l'identique :`n$deja)" }
    # 05/12/2026 (coordination, piste c de RESTRUCTURATION §7) : on journalise CE QUE le modèle du dessus reçoit (transmis), tronqué,
    # pour vérifier après coup que la demande de base et le contexte ont bien été transmis (pas perdus) lors d'un passage de relais.
    Etape-Parcours 'relance' @{ type = $r.type; raison = $r.raison; vers = $sup; transmis = (Couper (($consigne -replace '\s+', ' ').Trim()) 500) }
    $lieu = $r.type -eq 'lieu'   # la relance « lieu » apporte déjà son contexte (les emplacements trouvés) : pas de fil de conversation en plus
    if ($lieu) { $script:relanceLieu = $true } else { $script:relanceMesure = $true }
    try { Lancer-Goose $consigne -Fiche $Fiche -PourHistorique $PourHistorique -ModeleImpose $sup } finally { if ($lieu) { $script:relanceLieu = $false } else { $script:relanceMesure = $false } }
}
