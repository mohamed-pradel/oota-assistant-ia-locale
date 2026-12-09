# Module « goose » d'oOTA (refonte de l'aiguillage, étape I, 28/11/2026) : lancer Goose (l'IA qui agit sur le PC), le surveiller pendant
# son travail (gardien, boucles, budget) et contrôler sa réponse finale (contrôles de fin + surveillant unique). Chargé par assistant.ps1.
# $dossier = la racine du projet (dans un module, $PSScriptRoot serait le dossier modules\).
# Gardien caché : après $secondes, arrête les goose.exe lancés par CETTE fenêtre (jamais ceux d'une autre session)
# et écrit la raison dans $drapeau. oOTA tue le gardien si Goose finit à temps.
function Demarrer-Gardien([int]$secondes, [string]$drapeau, [string]$raison) {
    $cmd = "Start-Sleep -Seconds $secondes; `$g = @(Get-CimInstance Win32_Process -Filter `"Name='goose.exe' AND ParentProcessId=$PID`"); " +
           "if (`$g.Count) { Set-Content -Path '$drapeau' -Value '$raison' -Encoding UTF8; `$g | ForEach-Object { Stop-Process -Id `$_.ProcessId -Force } }"
    $code = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd))   # encodé : PowerShell 5.1 abîme les guillemets passés à un .exe
    try { Start-Process powershell -WindowStyle Hidden -PassThru -ArgumentList '-NoProfile', '-EncodedCommand', $code } catch { $null }
}
# smolagents : liste des FICHIERS que la fin du texte de Goose annonce comme créés / enregistrés, mais qui n'existent pas.
# Seulement les chemins de fichier complets (C:\…\nom.ext), sur une ligne qui annonce une réussite (pas « supprimé », « impossible »…).
function Verifier-Annonces([string]$fin) {
    $manquants = New-Object System.Collections.ArrayList
    if (-not $fin) { return @() }
    $reChemin = '(?i)\b[a-z]:\\(?:[^\\\r\n`"''«»<>|*?]+\\)*[^\\\r\n`"''«»<>|*?]*?\.[a-z0-9]{1,5}\b'
    foreach ($ligne in ($fin -split "`n")) {
        if ($ligne -notmatch '(?i)(cr[ée]{2}|enregistr|sauvegard|\b[ée]crit|g[ée]n[ée]r[ée]|copi[ée]|plac[ée]|pr[eê]t\b)' -or
            $ligne -match '(?i)supprim|effac|n.a pas|n.ai pas|pas (été|pu|r[ée]ussi)|impossible|[ée]chec|erreur|introuvable|existe pas') { continue }
        foreach ($m in [regex]::Matches($ligne, $reChemin)) {
            $p = $m.Value.Trim()
            if ($p -and -not (Test-Path -LiteralPath $p) -and $manquants -notcontains $p) { [void]$manquants.Add($p) }
        }
        # 05/12/2026 (l'utilisateur, essai en vrai : « le dossier a été créé » alors qu'il n'existe pas) : une création de DOSSIER
        # annoncée avec un lieu connu (« sur ton bureau », « dans Documents ») mais SANS chemin complet passait à travers (le 4B a
        # décrit une réussite sans agir). On résout le lieu (Dossier-Connu) et on vérifie que le dossier nommé y est vraiment.
        $mDoss = [regex]::Match($ligne, '(?i)\bdossier\s+(?:nomm[ée]|appel[ée]|intitul[ée])?\s*[«"'']?([\w .\-]+?)[»"'']?\s+(?:a\s+|ont\s+|est\s+|a bien\s+)?(?:été\s+|bien\s+)?(?:cr[éeè]{2}|enregistr\w*|plac[ée]\w*|g[ée]n[ée]r\w*)\b')
        if ($mDoss.Success) {
            $nomD = $mDoss.Groups[1].Value.Trim()
            $mLieu = [regex]::Match($ligne, '(?i)\b(?:sur|dans|sous)\s+(?:ton\s+|le\s+|la\s+|mon\s+|mes\s+|tes\s+)*(bureau|documents?|t[ée]l[ée]chargements?|images?|photos?|musiques?|vid[ée]os?)\b')
            if ($nomD -and $mLieu.Success) {
                $lieuP = Dossier-Connu ($mLieu.Groups[1].Value -replace '(?i)^photos?$', 'images')
                if ($lieuP) {
                    $chemD = Join-Path $lieuP $nomD
                    if (-not (Test-Path -LiteralPath $chemD) -and $manquants -notcontains $chemD) { [void]$manquants.Add($chemD) }
                }
            }
        }
    }
    return @($manquants)
}
# Session Goose : une VRAIE session continue tant qu'on travaille sur la MÊME tâche (ce que l'utilisateur voulait depuis le début),
# neuve quand la tâche change. Avant le 05/12 : une session neuve à CHAQUE demande (aucune continuité, « des petits Goose jetables »).
# Encore avant (jusqu'au 13/11) : toujours la même session (--resume), qui ramenait de vieux sujets après une compaction.
# Le milieu : on garde le nom de session tant que la tâche vit, et on la reprend (--resume) ; une tâche neuve => session neuve.
# On ne reprend qu'une session que CE processus a déjà ouverte ($sessionsGooseOuvertes) : après un redémarrage d'oOTA, on repart propre
# (on ne tente pas de reprendre une session qu'on n'est pas sûr de retrouver sur le disque).
$script:sessionsGooseOuvertes = @{}
function Choisir-Session-Goose {
    if ($null -eq $script:sessionsGooseOuvertes) { $script:sessionsGooseOuvertes = @{} }
    if ((Tache-Active) -and $script:tache.sessionGoose -and $script:sessionsGooseOuvertes[[string]$script:tache.sessionGoose]) {
        return [pscustomobject]@{ nom = [string]$script:tache.sessionGoose; reprendre = $true }
    }
    return [pscustomobject]@{ nom = ('oota_' + (Get-Date -Format 'yyyyMMdd_HHmmss_fff')); reprendre = $false }
}
function Lancer-Goose([string]$q, [switch]$Expert, [switch]$Docs, [string]$Fiche = 'aucune', [string]$Plan = '', [string]$PourHistorique = '', [string]$ModeleImpose = '') {
    Verifier-Lanceur
    # -Simuler (banc d'essai) : Goose n'est JAMAIS lancé. Le 11/11/2026 à 21 h 43, le relais Goose après un outil raté
    # a vraiment installé VLC pendant le banc -Outils.
    if ($Simuler) {
        Write-Host "  (simulation : Goose aurait pris le relais | fiche : $Fiche$(if ($Plan) { ' | avec le plan du chef' }) — rien n'a été lancé)" -ForegroundColor DarkGray
        # 21/11/2026 (sessions de test) : ce tour n'était pas gardé dans la conversation : la suite (« et l'autre ? », « tu l'as fait ? »)
        # n'avait plus son sujet. Comme pour les outils, l'historique garde CE qui aurait été fait.
        [void]$historique.Add(@{ role = 'user'; content = $(if ($PourHistorique) { $PourHistorique } else { $q }) })
        [void]$historique.Add(@{ role = 'assistant'; content = "(simulation) Goose aurait pris le relais$(if ($Fiche -and $Fiche -ne 'aucune') { " avec la fiche $Fiche" }) ; rien n'a été lancé."; source = 'pc' })
        return
    }
    # étape C de la refonte : budget de la demande épuisé = pas de session de plus (toutes les relances passent par ici)
    $horsBudget = Budget-Depasse
    if ($horsBudget) { Arreter-Budget $q $horsBudget $Fiche $PourHistorique; return }
    $script:budgetEpuise = ''
    $modele = if ($ModeleImpose) { $ModeleImpose } elseif ($Expert -and -not $Plan) { $modeleExpert } else { $modeleRapide }   # avec un plan, le 4B exécute ; une relance : le modèle au-dessus (étape D)
    $copiePages = Copier-Pages $Fiche
    if ($copiePages -and -not $Question) { Write-Host "  (pages du Bureau copiées avant le travail : $copiePages)" -ForegroundColor DarkGray }
    # Le petit modèle oublie souvent de consulter ses fiches : oOTA la lui impose
    $consigne = $q
    if ($Fiche -and $Fiche -ne 'aucune') {
        $chemin = Join-Path $dossierFiches "$Fiche\SKILL.md"
        $consigne = "Commence par lire la fiche de procédure avec cette commande : Get-Content -Raw -Encoding UTF8 `"$chemin`" ; puis suis ses étapes à la lettre pour répondre à la demande suivante. Demande de l'utilisateur : $q"
        Write-Host "  (fiche imposée : $Fiche)" -ForegroundColor DarkGray
    }
    elseif ($Plan) {
        $consigne = "Le chef d'équipe a préparé ce plan. Suis-le étape par étape, dans l'ordre : lance toi-même chaque commande en la COPIANT EXACTEMENT, caractère par caractère, tout ce qui suit « Commande : » (n'ajoute rien devant, ne change pas l'ordre des mots), regarde le résultat, puis passe à l'étape suivante. Si une étape échoue, corrige-la et continue. Termine par la vérification.`nPLAN :`n$Plan`n`nDemande de l'utilisateur : $q"
    }
    # 13/11/2026 (conversation de l'utilisateur) : Goose reprenait (--resume) TOUJOURS la même session, rechargée même le lendemain.
    # Elle accumulait toutes les vieilles demandes ; après une « compaction », le 4B y répondait de nouveau (« lance le jeu »
    # -> il reparlait des dépôts Git). Désormais : session NEUVE à chaque demande, et c'est oOTA qui lui donne le fil, court et
    # marqué « déjà traité », pour qu'il comprenne la demande sans repartir sur un ancien sujet.
    # une étape de tâche porte déjà son contexte (objectif, dernier compte rendu) : pas de fil en plus, qui mangeait la mémoire de Goose
    $ctx = if (-not $script:relanceLieu -and $q -notmatch '^TÂCHE EN COURS') { Contexte-Goose $q } else { '' }
    # 28/11/2026 (essai en vrai) : « crée un dossier essai-oota sur mon bureau… » -> le 4B a répondu à la question d'AVANT (une longue
    # explication dans le fil), malgré « DÉJÀ traités, ne les refais pas ». Un petit modèle suit ce qu'il lit en premier et en dernier :
    # la demande du moment est écrite en tête ET rappelée à la fin ; le fil est au milieu, pour comprendre seulement.
    if ($ctx) {
        $qCourt = Couper ((Sans-Annexes $q) -replace '\s+', ' ') 300
        $consigne = "DEMANDE À FAIRE MAINTENANT (la seule) : $qCourt`n---`n$ctx`n---`n$consigne`n---`nRappel : fais seulement la demande du moment (« $qCourt »), pas une demande du fil."
    }
    # 14/11/2026 : « le jeu que j'ai créé pour toi » -> Goose a fouillé le dossier du projet (vieux brouillons) : il ne savait pas que les
    # pages d'oOTA sont sur le Bureau. Une demande qui parle d'un jeu ou d'une page reçoit la liste de ce qu'oOTA a fait (sa mémoire).
    # 02/12/2026 : un fichier demandé avec son nom et son dossier (« chrono.html dans Documents\essais-oota ») : le chemin exact est donné,
    # et la mémoire des pages du Bureau n'est pas ajoutée (le 4B y lisait un vieux jeu du serpent au lieu de créer la page demandée).
    $fichierDemande = if ($q -notmatch '^TÂCHE EN COURS') { Fichier-Demande $q } else { '' }
    if ($fichierDemande) { $consigne += "`n(Fichier demandé par l'utilisateur : $fichierDemande . Écris-le exactement à ce chemin, avec ce nom, même si ta fiche propose un autre dossier.)" }
    if (-not $fichierDemande -and $q -match '(?i)\b(jeux?|pages?|serpent|snake|site)\b' -and $consigne -notmatch 'les pages faites par oOTA sont sur le Bureau') {
        $pagesO = @(Pages-Oota $q | Sort-Object LastWriteTime -Descending | Select-Object -First 3)
        if ($pagesO.Count) { $consigne += "`n(Mémoire d'oOTA : les pages faites par oOTA sont sur le Bureau, la plus récente d'abord : $(($pagesO | ForEach-Object { "$($_.FullName) ($($_.LastWriteTime.ToString('dd/MM HH:mm')))" }) -join ' ; '). Celles de l'utilisateur sont ailleurs, par exemple dans son ancien PC.)" }
    }
    if (Est-Question-Capacite $q) {
        $consigne += "`n(C'est une QUESTION, pas encore un ordre : l'utilisateur veut savoir si c'est possible. Fais seulement le repérage, en lecture seule (3 commandes au plus) : ce qu'il faut, ce qui est déjà là, ce qui manque. Puis réponds « oui » ou « non » avec ces points, et termine par une question courte : « je lance … ? ». Ne lance pas encore le gros travail.)"
        Write-Host "  (question de capacité : je regarde d'abord ce qu'il faut, puis je te demande avant de lancer)" -ForegroundColor DarkGray
    }
    $recette = if ($q -notmatch '^TÂCHE EN COURS' -and -not (Est-Question-Capacite $q)) { Trouver-Recette $q } else { $null }
    if ($recette) {
        $etapes = (@($recette.commandes) | ForEach-Object -Begin { $n = 0 } -Process { $n++; "$n) $_" }) -join "`n"
        $consigne += "`n(Mémoire d'oOTA : le $($recette.date), pour « $($recette.demande) », ces commandes ont marché :`n$etapes`nPars d'elles au lieu de chercher une autre méthode ; adapte seulement ce qui change d'une fois à l'autre (un numéro de processus, un nom, un chemin) en le relisant d'abord.)"
        Write-Host "  (je reprends une méthode qui a déjà marché : « $($recette.demande) »)" -ForegroundColor DarkGray
    }
    $consigne += "`nRéponds UNIQUEMENT à cette demande de l'utilisateur, pas aux anciennes. $(Maintenant)"   # étape H : chaque modèle connaît la date du jour
    $consigne += Adapter-Surnom "`n(Dans ta réponse finale, tutoie l'utilisateur et appelle-le « mon capitaine ».)" -Consigne   # idée n°75
    # OOTA_DANS_GOOSE : les scripts d'oOTA elle-même (installer.ps1…) refusent de tourner sous Goose (point 37 : son propre
    # installeur, lancé par erreur, a arrêté Ollama, son « cerveau », pendant 40 min)
    $ancienDansGoose = $env:OOTA_DANS_GOOSE; $env:OOTA_DANS_GOOSE = '1'; $script:dansGoose = $true
    # 16/11 : sans demande ni besoin, Goose a voulu installer PostgreSQL. L'installeur de logiciels (fiche installer-logiciel-verifie)
    # lit ce que l'utilisateur a demandé et ce que le repérage dit MANQUER, et refuse le reste.
    $env:OOTA_DEMANDE = "$(if ($script:tache) { $script:tache.objectif }) $(Sans-Annexes $q)"
    $env:OOTA_MANQUE = if ($script:tache -and $script:tache.reperage -match '(?m)^MANQUE : (.*)$') { $Matches[1] } else { '' }
    # 17/11 : début de la tâche (corbeille.ps1) : ce qui existait AVANT ne se supprime / déplace / renomme pas sans permission de l'utilisateur
    $env:OOTA_DEBUT_TACHE = if ($script:tache -and $script:tache.debut) { ([datetime]$script:tache.debut).ToString('o') } else { (Get-Date).ToString('o') }
    # 03/12 (Wi-Fi coupé) : corbeille.ps1 ne laisse lancer que les scripts d'oOTA (outils\), des fiches, ou écrits pendant la tâche
    $env:OOTA_PROJET = $dossier
    $racineAvant = @(Get-ChildItem -LiteralPath $script:dossier -Force -ErrorAction SilentlyContinue | ForEach-Object Name)
    Titre-Fenetre "travaille : $(if ($script:tache) { $script:tache.objectif } else { Sans-Annexes $q })"
    # nom de session choisi UNE fois pour cette demande : repris si on continue la même tâche, neuf sinon (voir Choisir-Session-Goose)
    $sess = Choisir-Session-Goose; $nomSession = $sess.nom; $reprendreDepart = $sess.reprendre
    # 05/12/2026 (l'utilisateur : « rends les transitions visibles, comme je vois ») : oOTA dit en toutes lettres qu'elle passe la main à Goose
    # (l'IA qui agit sur le PC), et si elle RESTE dans la même session (même tâche, Goose se souvient) ou en ouvre une neuve. Pas en mode
    # -Question (banc) ni pendant une relance (Relancer-Goose affiche déjà « ⚠ … avec <modèle> »), pour ne pas répéter.
    if (-not $Question -and -not $script:relanceLieu -and -not $script:relanceMesure) {
        $surQuoi = if ($script:tache) { $script:tache.objectif } else { Couper ((Sans-Annexes $q) -replace '\s+', ' ') 70 }
        if ($reprendreDepart) { Write-Host "  → je reste en session avec Goose pour continuer : « $surQuoi »" -ForegroundColor DarkCyan }
        else { Write-Host "  → je passe la main à Goose (il agit sur ton PC) pour : « $surQuoi »" -ForegroundColor DarkCyan }
    }
    for ($essai = 1; $essai -le 2; $essai++) {
        if ($essai -gt 1) { $horsBudget = Budget-Depasse; if ($horsBudget) { $script:budgetEpuise = $horsBudget; break } }
        if ($script:parcours) { $script:parcours.goose_sessions = [int]$script:parcours.goose_sessions + 1 }
        # essai 1 : la session choisie (reprise ou neuve) ; essai 2 : une relance/escalade a déjà fixé une session NEUVE plus bas (jamais reprise)
        if ($essai -eq 1) { $script:sessionGoose = $nomSession }
        $script:gooseDemarre = $false
        $reprendreSession = ($essai -eq 1) -and $reprendreDepart
        $a = @('run', '--name', $script:sessionGoose) + $(if ($reprendreSession) { @('--resume') } else { @() })
        $a += @('--model', $modele)
        # contexte selon le modèle (voir $ctxRapide) : Goose lit GOOSE_INPUT_LIMIT et l'envoie à Ollama (num_ctx), vérifié dans llm_request.jsonl
        $ancienLimite = $env:GOOSE_INPUT_LIMIT; $env:GOOSE_INPUT_LIMIT = if ($modele -eq $modeleRapide) { "$ctxRapide" } else { '16384' }   # le 8B reste à 16 384 (à 32 768 il déborde de la carte graphique)
        $ancienneTemp = $env:GOOSE_TEMPERATURE; $env:GOOSE_TEMPERATURE = $temperature.ToString([Globalization.CultureInfo]::InvariantCulture)   # même réglage de hasard que les réponses (voir $temperature)
        $a += Extensions-Goose (Sans-Annexes $q) -Docs:$Docs -Fiche $Fiche   # idées n°2 et 39 : seulement les extensions utiles
        # PowerShell 5.1 n'échappe pas les guillemets " passés à un .exe : un chemin entre guillemets
        # contenant un espace (ex. "C:\...\All projects") coupait la demande en plusieurs arguments.
        $argGoose = ($consigne -replace '(\\*)"', '$1$1\"') -replace '(\\+)$', '$1$1'
        $a += @('-t', $argGoose)
        # Surveillance (12/11/2026) : Goose 4B a tourné en rond 3 h après une « compaction » (demande trop longue).
        # Un gardien caché arrête CE Goose (enfant de cette fenêtre) au bout du temps limite, ou 4 min après une compaction.
        $drapeau = Join-Path $env:TEMP "oota_goose_coupe_$PID.txt"; Remove-Item $drapeau -ErrorAction SilentlyContinue
        $limite = if ($env:OOTA_GOOSE_LIMITE) { [int]$env:OOTA_GOOSE_LIMITE } elseif ($Plan) { 900 } else { 600 }
        $raisonGardien = 'temps limite dépassé'
        $resteB = Budget-Restant   # étape C : une session ne dépasse jamais le temps qui reste à la demande
        if ($resteB -and $resteB.s -lt $limite) { $limite = [math]::Max(30, [int]$resteB.s); $raisonGardien = 'budget de la demande épuisé (temps)' }
        $gardiens = @(Demarrer-Gardien $limite $drapeau $raisonGardien)
        # OpenHands (StuckDetector, 13/11/2026) : la MÊME action avec le MÊME résultat 3 fois de suite = Goose tourne en rond.
        # Avant, seul le gardien l'arrêtait, au bout de 10 min. Une action = la ligne « ▸ outil », ses paramètres et sa sortie.
        # 15/11/2026 (l'utilisateur : « je vois tout son texte, j'ai pas besoin de voir ça ») : Goose parle en JSON (--output-format
        # stream-json). oOTA n'affiche plus son brouillon (logo, commandes, sorties brutes) : une seule ligne d'état qui change
        # sur place (icône + ce qu'il fait), puis la réponse finale seule, mise en forme. Tout le brouillon reste visible avec !details.
        $a += @('--output-format', 'stream-json'); $script:dernierIncident = ''
        # idée n°31 : rappel propre à CE Goose (copie du rappel commun), où oOTA écrit l'aide après une erreur
        $rappelCommun = Join-Path $env:APPDATA 'Block\goose\config\rappel.md'; $rappelRun = Join-Path $env:TEMP "oota_rappel_$PID.md"; $ancienMoim = $env:GOOSE_MOIM_MESSAGE_FILE
        try { Copy-Item $rappelCommun $rappelRun -Force -ErrorAction Stop; $env:GOOSE_MOIM_MESSAGE_FILE = $rappelRun } catch { $rappelRun = $null }
        if ($rappelRun -and $script:surnom -ne 'mon capitaine') {   # idée n°75 : la copie de ce Goose suit le surnom du profil
            try { $tR = [IO.File]::ReadAllText($rappelRun, [Text.Encoding]::UTF8); [IO.File]::WriteAllText($rappelRun, $(if ($script:surnom) { $tR -replace '« ?mon capitaine ?»', "« $($script:surnom) »" } else { $tR -replace '«\s*mon capitaine\s*»,\s*', '' }), (New-Object Text.UTF8Encoding $false)) } catch {}
        }
        $derniereAide = ''; $dernierOutil = ''
        $suivi = @{ n = 0; compactions = 0; jetons = 0 }
        $brouillon = New-Object System.Text.StringBuilder; $reponseG = New-Object System.Text.StringBuilder
        $actions = New-Object System.Collections.ArrayList; $bouclee = $false; $resultatsOutils = New-Object System.Collections.ArrayList
        Etat-Goose 'pense' "oOTA réfléchit ($modele)…"
        # 15/11 (soir) : chaque commande de Goose part de SON dossier de départ (C:\Users\<utilisateur>) ; un « Set-Location <projet> » seul est
        # oublié à la commande suivante -> « composer install » a tourné hors du projet, puis Goose a vidé le vrai composer.json.
        # Pendant une tâche sur un projet, Goose démarre DANS le dossier du projet (même effet pour toutes ses commandes).
        $dossierAvantGoose = (Get-Location).Path
        if ((Tache-Active) -and $script:tache.dossier -and (Test-Path -LiteralPath ([string]$script:tache.dossier) -PathType Container)) { Set-Location -LiteralPath ([string]$script:tache.dossier) }
        # 09/12/2026 (essai en vrai, point 1) : Échap n'arrêtait pas Goose : goose.exe lisait le clavier de la console et prenait les touches
        # avant le veilleur. Son entrée est une entrée vide : le clavier reste au veilleur (Échap / « stop »).
        $null | & $goose @a 2>&1 | ForEach-Object {
            $ligneG = "$_"
            if ($ligneG -notmatch '^\s*\{') {   # bannière de Goose (logo, « goose is ready ») ou message d'erreur en texte
                if ($ligneG -match '(?i)error|failed|erreur') { [void]$brouillon.AppendLine($ligneG) }
                return
            }
            try { $ev = $ligneG | ConvertFrom-Json } catch { return }
            if ($ev.type -eq 'complete') { $suivi.jetons = [int]$ev.input_tokens; return }
            if ($ev.type -eq 'error') { [void]$brouillon.AppendLine("Request failed: $($ev.error)"); return }
            $m = $ev.message; if (-not $m) { return }
            foreach ($c in @($m.content)) {
                switch ([string]$c.type) {
                    'text' {
                        if ($m.role -ne 'assistant' -or -not $c.text) { break }
                        if (-not $reponseG.Length) { Etat-Goose 'ecrit' 'oOTA écrit sa réponse…' }
                        [void]$reponseG.Append($c.text); [void]$brouillon.Append($c.text)
                    }
                    'toolRequest' {
                        $suivi.n++; [void]$reponseG.Clear()   # la réponse finale = le texte APRÈS le dernier outil
                        $nomO = [string]$c.toolCall.value.name; $argsO = $c.toolCall.value.arguments
                        $detailO = if ($argsO.command) { [string]$argsO.command } elseif ($argsO) { $argsO | ConvertTo-Json -Compress -Depth 5 } else { '' }
                        [void]$brouillon.AppendLine("`n▸ $nomO`ncommand: $detailO")
                        $icone = if ($nomO -match 'internet|web') { 'cherche' } elseif ($nomO -match 'document|memory|memoire') { 'cherche' } else { 'agit' }
                        $quoi = if ($nomO -match 'recherche_internet') { "cherche sur Internet : $($argsO.requete)$($argsO.query)" } elseif ($nomO -match 'lire_page') { 'lit une page web' } elseif ($nomO -match 'document') { 'cherche dans tes documents' } elseif ($nomO -eq 'shell') { "commande $($suivi.n) : $detailO" } else { "étape $($suivi.n) : $nomO" }
                        Etat-Goose $icone $quoi
                        [void]$actions.Add("$nomO|$(([string]$detailO) -replace '\|', '¦')"); $dernierOutil = $nomO
                        # étape C : budget de commandes de la demande (toutes sessions comprises)
                        if ($script:parcours) {
                            $script:parcours.goose_commandes = [int]$script:parcours.goose_commandes + 1
                            if (-not $bouclee -and $script:parcours.goose_commandes -ge [int]$script:parcours.budget.commandes) {
                                $bouclee = $true; Set-Content -Path $drapeau -Value 'budget de la demande épuisé (commandes)' -Encoding UTF8
                                Get-CimInstance Win32_Process -Filter "Name='goose.exe' AND ParentProcessId=$PID" | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
                            }
                        }
                    }
                    'toolResponse' {
                        $sortieO = (@($c.toolResult.value.content) | Where-Object { $_.type -eq 'text' } | ForEach-Object { $_.text }) -join "`n"
                        if (-not $sortieO -and $c.toolResult.status -ne 'success') { $sortieO = "ERREUR : $($c.toolResult.error)$($c.toolResult.value)" }
                        $court = if ($sortieO.Length -gt 1500) { $sortieO.Substring(0, 1500) + ' […]' } else { $sortieO }
                        [void]$brouillon.AppendLine($court.Trim())
                        if ($rappelRun -and ($c.toolResult.status -ne 'success' -or $c.toolResult.value.isError -or $sortieO -match "(?i)n'est pas reconnu|CommandNotFound|Impossible de trouver|Cannot find|ParserError|Jeton inattendu|Accès refusé|Access is denied|not found|introuvable|unsupported image format|Commande non reconnue|n.a pas été reconnu|Valeur d.argument requise|jeton « &&|\[critical\]|could not find|Command exited with code [1-9]")) {
                            $aide = Aide-Erreur $dernierOutil (([string]$actions[$actions.Count - 1] -split '\|')[1] -replace '¦', '|') $sortieO
                            if ($aide -and $aide -ne $derniereAide) { Noter-Aide $rappelRun $aide; $derniereAide = $aide; [void]$brouillon.AppendLine("[aide d'oOTA pour le tour suivant : $aide]") }
                            Noter-Incident "commande « $(Couper (([string]$actions[$actions.Count - 1] -split '\|')[1] -replace '¦', '|') 160) » ratée : $(Couper ((($sortieO -split "`n") | Where-Object { $_.Trim() } | Select-Object -First 1) -as [string]) 160)$(if ($aide) { " (aide : $(Couper $aide 120))" })"
                        }
                        if ($actions.Count) { $actions[$actions.Count - 1] = $actions[$actions.Count - 1] + '|' + $(if ($sortieO.Length -gt 4000) { $sortieO.Substring(0, 2000) + "`n[…]`n" + $sortieO.Substring($sortieO.Length - 2000) } else { $sortieO }) }
                        [void]$resultatsOutils.Add("Commande : $(([string]$actions[$actions.Count - 1] -split '\|')[1] -replace '¦', '|')`nRésultat : $(if ($sortieO.Length -gt 2000) { $sortieO.Substring(0, 2000) + ' […]' } else { $sortieO.Trim() })")
                        # OpenHands (StuckDetector, 13/11/2026) : la MÊME action avec le MÊME résultat 3 fois de suite = Goose tourne en rond.
                        # Start-Sleep : attendre une installation en relisant le même journal est normal (consigne des 30 s)
                        $n = $actions.Count
                        # Idée n°32 (OpenHands, 15/11) : aussi l'alternance A-B-A-B-A-B (deux commandes qui se renvoient la balle, mêmes résultats).
                        # (Le « monologue » d'OpenHands n'arrive pas ici : avec goose run, une réponse sans outil termine le tour.)
                        $memeTrois = $n -ge 3 -and $actions[$n - 1] -eq $actions[$n - 2] -and $actions[$n - 2] -eq $actions[$n - 3]
                        $pingPong = $n -ge 6 -and $actions[$n - 1] -ne $actions[$n - 2] -and $actions[$n - 1] -eq $actions[$n - 3] -and $actions[$n - 3] -eq $actions[$n - 5] -and $actions[$n - 2] -eq $actions[$n - 4] -and $actions[$n - 4] -eq $actions[$n - 6]
                        # Étape D (refonte, 28/11) : détecteur de boucle sur TOUTE la demande : la même commande avec le même résultat 3 fois,
                        # même pas de suite, même dans des sessions différentes (chaque relance repartait d'une session vide et refaisait tout).
                        $repetee = $false
                        if ($script:actionsDemande -is [hashtable]) { $cleG = Couper ([string]$actions[$n - 1]) 600; $script:actionsDemande[$cleG] = 1 + [int]$script:actionsDemande[$cleG]; $repetee = $script:actionsDemande[$cleG] -ge 3 }
                        if (-not $bouclee -and ($memeTrois -or $pingPong -or $repetee) -and $actions[$n - 1] -notmatch 'Start-Sleep') {
                            $bouclee = $true
                            Set-Content -Path $drapeau -Value $(if ($pingPong) { 'deux commandes en alternance, 3 fois chacune, avec les mêmes résultats' } elseif ($memeTrois) { 'la même commande 3 fois de suite, avec le même résultat' } else { 'la même commande 3 fois dans cette demande, avec le même résultat' }) -Encoding UTF8
                            Get-CimInstance Win32_Process -Filter "Name='goose.exe' AND ParentProcessId=$PID" | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
                        }
                    }
                    'systemNotification' {
                        # 15/11/2026 (point 15) : au départ, Goose envoie déjà ~11 200 tokens (son prompt + .goosehints + outils, mesuré),
                        # le résumé automatique se déclenche à 13 100. Après un résumé, le 4B perd le fil (mesuré : il n'écrit plus que des
                        # guillemets) et le relance en boucle (12 min sans réponse, 4 résumés). oOTA l'arrête AU PREMIER résumé et répond
                        # elle-même avec ce qui a déjà été trouvé.
                        if ([string]$c.msg -match 'auto-compact' -and -not $bouclee) {
                            $suivi.compactions++; $bouclee = $true
                            [void]$brouillon.AppendLine("`n[$($c.msg)]")
                            Set-Content -Path $drapeau -Value 'compaction' -Encoding UTF8
                            Get-CimInstance Win32_Process -Filter "Name='goose.exe' AND ParentProcessId=$PID" | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
                        }
                    }
                }
            }
        }
        Etat-Goose 'fin' ''
        # étape A : CHAQUE session de Goose entre dans le dossier (avant, seule la dernière, celle qui répondait, était notée ;
        # les sessions relancées disparaissaient, et le surveillant ne pouvait pas savoir ce qui avait déjà été essayé)
        Etape-Parcours 'goose' @{ session = $script:sessionGoose; modele = $modele; fiche = $Fiche; essai = $essai; commandes = @($actions | Select-Object -First 40 | ForEach-Object { Couper ([string]$_) 400 }); finale = (Couper $reponseG.ToString().Trim() 1500) }
        # la session a vraiment tourné (du texte, une commande ou une réponse) : le prochain tour de la MÊME tâche la reprend (--resume)
        if ($brouillon.Length -or $reponseG.Length -or $actions.Count) {
            $script:sessionsGooseOuvertes[$script:sessionGoose] = $true
            if (Tache-Active) { $script:tache.sessionGoose = $script:sessionGoose }
        }
        if ($script:modeProjet -and $script:actionsEtapeProjet -is [Collections.ArrayList]) { foreach ($x in $actions) { [void]$script:actionsEtapeProjet.Add([string]$x) } }   # étape G : les sorties entières, pour vérifier la preuve
        Set-Location -LiteralPath $dossierAvantGoose
        $env:GOOSE_INPUT_LIMIT = $ancienLimite; $env:GOOSE_TEMPERATURE = $ancienneTemp
        if ($rappelRun) { $env:GOOSE_MOIM_MESSAGE_FILE = $ancienMoim; Remove-Item $rappelRun -ErrorAction SilentlyContinue }
        foreach ($g in $gardiens) { if ($g -and -not $g.HasExited) { try { $g.Kill() } catch {} } }
        Verifier-Arret   # Goose coupé par Échap / « stop » : pas de relance, pas de bilan
        $script:gooseDemarre = $true
        $script:brouillonGoose = $brouillon.ToString()
        $script:reponseGoose = $reponseG.ToString().Trim()
        # 23/11/2026 (test en vrai, n°202) : « Mon capitaine, The model returned an empty response. Please resend your message to
        # continue. » : le message technique de Goose (le modèle n'a rien écrit) était donné comme réponse. oOTA dit à la place ce
        # que les commandes ont vraiment fait (ou qu'elle n'a pas de réponse), en français.
        if ($script:reponseGoose -match $reGooseVide) {
            Write-Host "  (le modèle de Goose n'a rien écrit à la fin : je te dis moi-même ce que les commandes ont fait)" -ForegroundColor DarkGray
            $script:reponseGoose = if ($resultatsOutils.Count) { Bilan-Partiel $q @($resultatsOutils) } else { '' }
        }
        $texte = $script:brouillonGoose
        if ((Test-Path $drapeau) -and (Get-Content $drapeau -Raw -Encoding UTF8).Trim() -eq 'compaction') {
            Remove-Item $drapeau -ErrorAction SilentlyContinue
            Write-Host "  (Goose arrivait au bout de sa mémoire après $($suivi.n) commande(s) : je m'arrête et je te dis ce que j'ai déjà trouvé)" -ForegroundColor DarkGray
            $script:reponseGoose = Bilan-Partiel $q @($resultatsOutils)
            $script:dernierIncident = "Goose ($modele) a rempli sa mémoire de travail après $($suivi.n) commande(s) : oOTA l'a arrêté et a résumé ce qui était trouvé."
            $script:arretGoose = 'mémoire pleine'
            break
        }
        if (Test-Path $drapeau) {
            $pourquoi = (Get-Content $drapeau -Raw -Encoding UTF8).Trim(); Remove-Item $drapeau -ErrorAction SilentlyContinue
            if ($pourquoi -match '^budget') { $script:budgetEpuise = $(if ($pourquoi -match 'commandes') { Budget-Depasse } else { '' }); if (-not $script:budgetEpuise) { $script:budgetEpuise = "j'ai atteint le temps que je me donne pour une demande ($($script:parcours.budget.temps_s) s)" }; break }
            Write-Host "  ⚠ oOTA : Goose ($modele) tournait en rond ($pourquoi) : je l'ai arrêté." -ForegroundColor Yellow
            $script:dernierIncident = "Goose ($modele) tournait en rond ($pourquoi) après $($suivi.n) commande(s) : oOTA l'a arrêté."
            Noter-Incident "Goose tournait en rond ($pourquoi), dernière commande : $(Couper (([string]$actions[$actions.Count - 1] -split '\|')[1] -replace '¦', '|') 160)"
            $modeleSup = Modele-Au-Dessus $modele
            if ($essai -eq 1 -and $modeleSup -ne $modele -and (Peut-Relancer 'boucle')) {
                # Escalade automatique (règle de l'utilisateur) : modèle au-dessus, session NEUVE (l'historique repris remplissait la mémoire).
                # Étape D : c'est LA relance de la demande (le surveillant n'en accorde qu'une), et la session neuve sait ce qui a déjà été essayé.
                Etape-Parcours 'relance' @{ type = 'boucle'; raison = "Goose tournait en rond ($pourquoi)"; vers = $modeleSup }
                $modele = $modeleSup; $script:gooseDemarre = $false; $script:sessionGoose = 'oota_' + (Get-Date -Format 'yyyyMMdd_HHmmss')
                $dejaB = Deja-Essaye; if ($dejaB) { $consigne = "$consigne`n(Déjà essayé dans cette demande, sans aboutir : ne le refais pas à l'identique, change de méthode.`n$dejaB)" }
                Write-Host "  oOTA relance avec $modele, dans une session neuve..." -ForegroundColor Yellow
                continue
            }
            $script:gooseDemarre = $false; $script:sessionGoose = 'oota_' + (Get-Date -Format 'yyyyMMdd_HHmmss')
            # 15/11 : jamais de fin sans réponse. S'il a déjà trouvé des choses, oOTA les dit ; sinon elle explique ce qui a coincé.
            if ($resultatsOutils.Count) { $script:reponseGoose = Bilan-Partiel $q @($resultatsOutils) }
            else { $script:reponseGoose = "Mon capitaine, je n'ai pas réussi : Goose s'est arrêté ($pourquoi) sans rien trouver. Essaie de découper la demande en plus petites étapes, ou !expert s'il s'agit de code." }
            $script:arretGoose = "tournait en rond ($pourquoi)"
            break
        }
        if ($texte -match 'Ran into this error|Request failed') {
            $raison = if ($texte -match "model '([^']+)' not found") { "le modèle « $($Matches[1]) » est introuvable" }
                      elseif ($texte -match 'timed out|timeout') { "Ollama a mis trop de temps à répondre" }
                      elseif ($texte -match 'connect|refused') { "Ollama ne répond pas (est-il lancé ?)" }
                      else { "erreur technique de Goose" }
            Write-Host "`n  ⚠ oOTA : Goose a rencontré un problème ($raison)." -ForegroundColor Yellow
            $script:dernierIncident = "Goose a rencontré un problème technique : $raison."
            # nuit du 15/11 (point 38) : Ollama arrêté -> oOTA le relance ELLE-MÊME avant de réessayer (pas besoin d'IA pour ça)
            if ($raison -match 'Ollama ne répond pas|trop de temps') { [void](Relancer-Ollama) }
            if ($essai -eq 1) { Write-Host "  oOTA relance automatiquement une fois..." -ForegroundColor Yellow; $script:gooseDemarre = $false; $script:sessionGoose = 'oota_' + (Get-Date -Format 'yyyyMMdd_HHmmss'); continue }
            Write-Host "  Échec après 2 essais. Détails dans : $env:APPDATA\Block\goose\data\logs" -ForegroundColor Yellow
        }
        break
    }
    $env:OOTA_DANS_GOOSE = $ancienDansGoose; $script:dansGoose = $false
    # Nuit du 15/11 (point 33) : Goose a écrit un faux composer.json dans le dossier d'oOTA, puis composer y a mis vendor\ et composer.lock.
    # Ce qui APPARAÎT à la racine du dossier d'oOTA pendant un travail de Goose est mis de côté (sauvegardes\deposes-par-goose\), pas effacé.
    if (-not $Simuler -and $racineAvant.Count) {
        $nouveaux = @(Get-ChildItem -LiteralPath $script:dossier -Force -ErrorAction SilentlyContinue | Where-Object { $racineAvant -notcontains $_.Name -and $_.Name -notmatch '^(memoire_conversation\.json|.*\.tmp)$' })
        if ($nouveaux.Count) {
            $cote = Join-Path $script:dossier ("sauvegardes\deposes-par-goose\" + (Get-Date -Format 'yyyyMMdd_HHmmss'))
            New-Item -ItemType Directory -Force $cote | Out-Null
            foreach ($n in $nouveaux) { try { Move-Item -LiteralPath $n.FullName -Destination $cote -Force -ErrorAction Stop } catch {} }
            Write-Host "  ⚠ oOTA : Goose a créé $($nouveaux.Count) élément(s) dans MON dossier ($(($nouveaux | ForEach-Object Name) -join ', ')) : je les ai mis de côté dans $cote." -ForegroundColor Yellow
            $script:dernierIncident = "Goose a créé des fichiers dans le dossier d'oOTA ($(($nouveaux | ForEach-Object Name) -join ', ')) : mis de côté dans $cote."
            if ($script:tache) { $script:tache.derniere = "$($script:tache.derniere)`n(oOTA : tu avais créé $(($nouveaux | ForEach-Object Name) -join ', ') dans le dossier d'oOTA, qui n'est pas le projet ; c'est retiré. Travaille dans le dossier du projet.)" }
        }
    }
    # étape C : budget atteint pendant (ou entre) les sessions : bilan honnête et question, sans aucune relance de plus
    if ($script:budgetEpuise) { $rB = $script:budgetEpuise; $script:budgetEpuise = ''; $script:arretGoose = ''; Arreter-Budget $q $rB $Fiche $PourHistorique @($resultatsOutils); return }
    # --- Contrôles de fin et surveillant unique (étape D de la refonte, 28/11/2026) ---------------------------------------------
    # Chaque contrôle ci-dessous PROPOSE une raison de relancer ($relance), dans cet ordre de priorité ; il ne relance plus lui-même.
    # Une seule décision à la fin (Peut-Relancer) : au plus une relance par demande, avec le modèle au-dessus et ce qui a déjà été
    # essayé. Une raison refusée (relance déjà faite, budget atteint) est dite franchement à l'utilisateur sous la réponse.
    # 15/11 : les contrôles de fin lisent la RÉPONSE FINALE de Goose (le texte après sa dernière commande), plus le brouillon.
    $finale = [string]$script:reponseGoose
    $finGoose = $finale.Substring([math]::Max(0, $finale.Length - 700))
    $relance = $null; $peut = Peut-Relancer 'relance'
    # 30/11/2026 (l'utilisateur, n°281 : « encore une fois oOTA n'a pas fait le switch vers une IA libre ») : le relais vers le modèle
    # passé par Heretic n'existait que dans Repondre (réponses directes). Une demande partie chez Goose qui finissait par un refus
    # de règles était jugée « pas faite » et relancée… avec le 8B, plus bridé encore. Un refus de règles n'est pas un travail
    # inachevé à refaire : c'est le modèle qui ne veut pas. Quel que soit le chemin, il passe donc au modèle libre, qui répond.
    $libreG = Modele-Libre
    if ($finale -and $libreG -and -not $script:modeProjet -and -not $script:dansRedirectionLibre -and (Est-Refus-Regles $finale)) {
        Write-Host "`n  ($(Nom-Court-Modele $modele) a refusé au nom de ses règles : je redemande au modèle libre ($(Nom-Court-Modele $libreG), passé par Heretic))" -ForegroundColor DarkYellow
        Etape-Parcours 'refus-libre' @{ qui = 'code'; raison = "Goose ($modele) a refusé ; redemandé à $libreG"; refus = (Couper $finale 200) }
        $qL = $q -replace "(?s)\n\n\((oOTA a déjà cherché|oOTA a vérifié|Ta réponse précédente|Déjà fait dans cette demande).*$", ''
        $sysL = @{ role = 'system'; content = "Tu es oOTA, l'assistante de l'utilisateur, sur son PC. Réponds directement à sa demande, en français, de façon utile et concrète. Tutoie-le." }
        $script:dansRedirectionLibre = $true
        try { $repL = Repondre (@($sysL) + @($historique | Select-Object -Last 4) + @(@{ role = 'user'; content = $qL })) $libreG } finally { $script:dansRedirectionLibre = $false }
        if ($repL) {
            $pourHistoL = if ($PourHistorique) { $PourHistorique } else { Sans-Annexes $q }
            [void]$historique.Add(@{ role = 'user'; content = $pourHistoL }); [void]$historique.Add(@{ role = 'assistant'; content = (Couper ([string]$repL) 1500) })
            Noter $pourHistoL 'refus-libre-goose' $repL
            return
        }
    }
    # 13/11/2026 : Goose finit par « je ne trouve pas le dossier » ou « peux-tu me donner le chemin ? » -> oOTA localise ELLE-MÊME
    # (outils\localiser.ps1 : carnet, disque, Internet ; le résultat est retenu) et relance Goose avec les emplacements trouvés.
    if ($peut -and $finGoose -match $reDemandeLieu) {
        $trouve = Localiser $q
        if ($trouve -match 'MEILLEUR RÉSULTAT') {
            Write-Host ($trouve -split "`n" | Select-Object -First 4 | ForEach-Object { "    $_" } | Out-String).TrimEnd() -ForegroundColor DarkGray
            $relance = @{ type = 'lieu'; raison = 'Goose demandait où c''est'; message = "oOTA a trouvé elle-même l'emplacement : je relance Goose avec."; fiche = 'aucune'
                          consigne = "$q`n`n(oOTA a déjà cherché où c'est, sur tout le PC et sur Internet. Résultat :`n$trouve`nUtilise ces emplacements. Ne demande JAMAIS le chemin à l'utilisateur : s'il en faut un autre, lance toi-même localiser.ps1 avec un autre mot.)" }
        }
    }
    # smolagents (final_answer_checks, 13/11/2026) : la réponse finale est VÉRIFIÉE par du code avant d'être acceptée.
    # Goose écrit parfois « j'ai créé le fichier C:\… » sans l'avoir fait : oOTA vérifie chaque fichier annoncé.
    if (-not $relance) {
        $manquants = @(Verifier-Annonces $finGoose)
        if ($manquants.Count) {
            $relance = @{ type = 'annonce'; raison = "fichiers ou dossiers annoncés mais absents : $($manquants -join ' ; ')"; message = "oOTA a vérifié : Goose annonce des fichiers ou dossiers qui n'existent pas ($($manquants -join ' ; ')) : je lui fais refaire le travail."
                          incident = "fichiers ou dossiers annoncés comme créés mais absents : $($manquants -join ' ; ')"
                          consigne = "$q`n`n(oOTA a vérifié ton travail : ces fichiers ou dossiers que tu as annoncés comme créés n'existent pas : $($manquants -join ' ; '). La tâche n'est donc pas finie. Fais-la vraiment, puis prouve-le avec Test-Path avant de répondre.)" }
        }
    }
    # 13/11/2026 (l'utilisateur : « quand elle dit qu'elle va faire quelque chose, elle s'arrête ») : Goose finissait par « je vais vérifier… »
    # ou « veux-tu que je le fasse ? » SANS commande après -> rien ne se passait.
    # Nuit du 15/11 (points 21 et 22, demandes de l'utilisateur) : pendant une tâche qu'il a confiée (feu vert), une question de permission,
    # une promesse sans action, un arrêt de Goose (mémoire pleine, boucle) ou un faux « c'est prêt » ne reviennent PAS vers lui : oOTA
    # répond « oui, continue » à sa place et lance l'étape suivante avec le contexte de la tâche. Seules les vraies décisions (supprimer,
    # payer, mot de passe, choix personnel) lui sont posées. 3 étapes de suite au plus, dans la limite du budget de la demande.
    $preuveManque = if ($finale) { Succes-Sans-Preuve $finale @($actions) } else { '' }
    # 16/11 : « ✅ Fait ! Le projet est en marche… tu peux vérifier la page » : la dernière commande (le serveur lancé) avait réussi,
    # mais personne n'avait ouvert la page, qui répondait 500. Pendant une tâche, une réussite annoncée doit être PROUVÉE (Tache-Prouvee).
    if (-not $preuveManque -and $finale -and (Tache-Active) -and $finale -notmatch $rePlan -and
        $finale -match "(?i)✅|\b(fait|termin[eé]|pr[eê]te?|en marche|install[eé]e?)\s*!|\b(est|sont) (bien |maintenant )?(pr[eê]te?s?|install[eé]e?s?|en marche|op[eé]rationnel\w*|fonctionnel\w*|lanc[eé]e?s?)\b|tout (est (pr[eê]t|bon|en place)|fonctionne|marche)" -and
        ($raisonP = Raison-Non-Prouvee $finale @($actions))) {
        $preuveManque = $raisonP
    }
    # 20/11 : pour une page ou un jeu, oOTA la teste elle-même à chaque fin d'étape, quelle que soit la tournure.
    # 23/11/2026 (n°206) : la preuve vaut pour toute la TÂCHE : une étape sans commande peut s'appuyer sur celles d'avant.
    if ((Tache-Active) -and $preuveManque -match "aucune commande ne l'a vérifié" -and @(@($script:tache.actions) | Where-Object { $_ -and ([string]$_ -split '\|', 2)[0] -notmatch 'load_skill|todo' }).Count) { $preuveManque = '' }
    if (Tache-Active) { $script:tache.actions = @(@(@($script:tache.actions) | Where-Object { $_ }) + @($actions) | Select-Object -Last 40) }
    $actionsPreuve = if (Tache-Active) { @($script:tache.actions) } else { @($actions) }   # n°206 : les commandes de toute la tâche
    # 02/12/2026 (nuit, chrono.html) : hors d'une tâche, une page écrite sans test passait (« ouvert et vérifié », chrono lancé avant le
    # clic) : le code teste lui-même la page de toute demande faite avec la fiche des pages, comme pendant une tâche.
    if (-not $preuveManque -and $finale -and (((Tache-Active) -and [string]$script:tache.fiche -eq 'creer-page-web') -or $Fiche -eq 'creer-page-web')) {
        $pt = if (Tache-Active) { Page-Testee-Maintenant $finale } else { Page-Testee-Maintenant $finale @(@(Chemins-Html $finale) + @($fichierDemande)) }
        if ($pt) { $preuveManque = $pt; Noter-Incident "page annoncée finie mais en échec au test d'oOTA" }
    }
    if (Tache-Active) { Noter-Etape-Tache $finale @($resultatsOutils) }
    $queueT = $finale.Substring([math]::Max(0, $finale.Length - 450))
    $raisonSuite = ''
    if ($script:arretGoose) { $raisonSuite = "Goose s'est arrêté ($($script:arretGoose))" }
    # 15/11 (soir) : pendant une tâche confiée, un silence (aucun compte rendu) est un arrêt comme un autre.
    elseif (-not $finale.Trim() -and (Tache-Active)) { $raisonSuite = "Goose s'est arrêté (sans écrire de compte rendu)" }
    elseif ($preuveManque) { $raisonSuite = "la réponse dit que c'est prêt, mais $preuveManque" }
    else { $mS = [regex]::Match($queueT, "$reDemandePermission|$rePromesseVide|$reQuestionAgir"); if ($mS.Success -and $queueT.Substring($mS.Index) -notmatch '▸|command:') { $raisonSuite = "elle demandait « $($mS.Value.Trim()) »" } }
    $script:arretGoose = ''
    $pourHisto = if ($PourHistorique) { $PourHistorique } else { Sans-Annexes $q }
    if (-not $relance -and $raisonSuite -and (Tache-Active) -and $script:tache.feuVert -and -not (Decision-Demandee $queueT) -and (Peut-Relancer 'suite-tache')) {
        $script:autoSuites++
        $resume = ($finale -replace '\s+', ' ').Trim(); if ($resume.Length -gt 170) { $resume = $resume.Substring(0, 170) + '…' }
        Write-Host "  ↻ oOTA continue toute seule (étape $($script:autoSuites + 1)) : $raisonSuite. Tu as donné ton feu vert : je ne te redemande pas." -ForegroundColor DarkCyan
        if ($resume) { Write-Host "    où j'en suis : $resume" -ForegroundColor DarkGray }
        Etape-Parcours 'relance' @{ type = 'suite-tache'; raison = $raisonSuite }
        $script:tache.indexHisto = $historique.Count
        $noteSuite = if ($preuveManque) { "oOTA a vérifié ton dernier compte rendu : il disait que c'était prêt, mais $preuveManque. Ce n'est donc pas fini." } elseif ($raisonSuite -match '^Goose') { "Ta session précédente s'est arrêtée ($($raisonSuite -replace '^Goose s.est arrêté ', '')) : tu repars avec une mémoire vide et ce compte rendu. Ne refais pas ce qui est déjà fait." } else { "Tu demandais la permission : oOTA te répond à la place de l'utilisateur : oui, continue, sans redemander." }
        Lancer-Goose (Message-Tache '' $noteSuite) -Fiche $Fiche -Expert:$Expert -PourHistorique $pourHisto
        return
    }
    # 20/11/2026 : quand oOTA s'arrête avec une preuve manquante, elle dit franchement ce qui n'est PAS fini.
    if ($raisonSuite -and (Tache-Active) -and $script:tache.feuVert -and -not $script:modeProjet -and -not (Peut-Relancer 'suite-tache')) { $script:noteLimite = "$(if ($preuveManque) { "(Attention : ce n'est PAS fini, même si le message ci-dessus le dit : $preuveManque.)`n" })(J'ai enchaîné $($script:autoSuites + 1) étapes toute seule. Je m'arrête un instant pour te montrer où j'en suis : tape « continue » et je reprends là où j'en suis.)" }
    if (-not $raisonSuite -and (Tache-Active) -and (Tache-Prouvee $finale @($actions))) { $script:tache.fini = $true }
    $queue = $finale.Substring([math]::Max(0, $finale.Length - 350))
    # 14/11 (idée n°35) : même contrôle pour le travail RENVOYÉ à l'utilisateur (« exécute-le toi-même », « utilise l'explorateur »)
    $mP = [regex]::Match($queue, "$rePromesseVide|$reQuestionAgir|$reRenvoiTravail")
    if (-not $relance -and -not $script:noteLimite -and $mP.Success -and $queue.Substring($mP.Index) -notmatch '▸|command:' -and -not ((Tache-Active) -and (Decision-Demandee $queue))) {
        $relance = @{ type = 'promesse'; raison = "fin par « $($mP.Value) » sans le faire"; message = "oOTA : Goose annonce ou renvoie une action sans la faire (« $($mP.Value) ») : je le relance pour qu'il la fasse."
                      incident = "Goose a fini par « $($mP.Value) » sans le faire"
                      consigne = "$q`n`n(Ta réponse précédente se terminait par « $($mP.Value) » sans que tu le fasses. L'utilisateur attend le résultat, pas une promesse, ni une question, ni des instructions pour qu'il le fasse lui-même : tu as un accès complet au PC, fais-le maintenant avec tes outils (shell PowerShell), puis donne le résultat. Si une commande a échoué, essaie une autre méthode. Si c'est déjà fait, montre ce qui le prouve.)" }
    }
    # Nuit du 15/11 (point 31) : une réussite annoncée doit tenir face au dernier résultat.
    if (-not $relance -and -not (Tache-Active) -and $preuveManque) {
        $relance = @{ type = 'preuve'; raison = "réussite annoncée sans preuve : $preuveManque"; message = "oOTA a vérifié : la réponse dit que c'est prêt, mais $preuveManque : je relance Goose pour qu'il finisse vraiment."
                      incident = "réussite annoncée sans preuve : $preuveManque"
                      consigne = "$q`n`n(oOTA a vérifié ta réponse précédente : elle disait que c'était prêt, mais $preuveManque. Ce n'est donc pas fini : corrige ce qui a échoué, puis prouve par une commande que ça marche avant de le dire.)" }
    }
    # 02/12/2026 : le fichier demandé à un chemin précis doit y être (voir Fichier-Demande)
    if (-not $relance -and $fichierDemande -and -not (Test-Path -LiteralPath $fichierDemande)) {
        $relance = @{ type = 'annonce'; raison = "le fichier demandé n'existe pas : $fichierDemande"; message = "oOTA a vérifié : le fichier demandé ($fichierDemande) n'existe pas : je relance Goose pour qu'il le crée à cet endroit."
                      incident = "fichier demandé absent : $fichierDemande"
                      consigne = "$q`n`n(oOTA a vérifié : le fichier demandé $fichierDemande n'existe pas. Crée-le exactement à ce chemin (crée le dossier s'il manque), teste-le, puis réponds.)" }
    }
    # 02/12/2026 : « j'ai vérifié / testé » sans aucune commande de contrôle après la dernière écriture (voir Verification-Inventee)
    $verifInv = if ($finale) { Verification-Inventee $finale @($actions) } else { '' }
    if (-not $relance -and $verifInv) {
        $relance = @{ type = 'verification'; raison = "« $verifInv » sans aucune commande de test après la modification"; message = "oOTA a vérifié : la réponse dit « $verifInv », mais aucune commande n'a testé le résultat après la modification : je relance Goose pour qu'il teste vraiment."
                      incident = "vérification annoncée sans commande de test (« $verifInv »)"
                      consigne = "$q`n`n(oOTA a relu ton travail : tu as écrit « $verifInv », mais aucune commande n'a relu ni testé le résultat après ta dernière modification. Teste-le maintenant avec une commande (relire le fichier, lancer le programme, tester la page), corrige si besoin, puis réponds avec ce que la commande affiche.)" }
    }
    # Idée n°41 : chiffres sans mesure (voir Chiffres-Sans-Preuve)
    if (-not $relance -and $finale -and (Chiffres-Sans-Preuve $finale @($actionsPreuve))) {
        $relance = @{ type = 'chiffres'; raison = 'chiffres sans mesure'; message = "oOTA a vérifié : les chiffres de la réponse ne viennent d'aucune commande lancée (réponse sans preuve) : je relance Goose pour qu'il mesure vraiment."
                      incident = 'chiffres donnés sans aucune commande de mesure'
                      consigne = "$q`n`n(oOTA a vérifié ta réponse précédente : ses chiffres ne venaient d'aucune commande, ils étaient donc devinés. Lance maintenant les commandes de mesure avec l'outil shell, puis réponds seulement avec les valeurs qu'elles affichent.)" }
    }
    # 19/11/2026 (point 34) : un constat sur le PC sans aucune commande (voir Constat-Sans-Commande)
    if (-not $relance -and $finale -and -not (Est-Question-Capacite $q) -and (Constat-Sans-Commande $finale @($actionsPreuve))) {
        $relance = @{ type = 'constat'; raison = 'constat sans commande'; message = "oOTA a vérifié : la réponse décrit l'état du PC sans avoir lancé aucune commande (réponse devinée) : je relance Goose pour qu'il regarde vraiment."
                      incident = 'constat sur le PC donné sans aucune commande'
                      consigne = "$q`n`n(oOTA a vérifié ta réponse précédente : elle décrivait l'état du PC sans qu'aucune commande ait été lancée, elle était donc devinée. Regarde maintenant avec l'outil shell (par exemple Get-Command, Get-Process, Get-ChildItem), puis réponds seulement avec ce que les commandes affichent.)" }
    }
    # 17/11/2026 : le juge des actions relit aussi Goose. Il ne tourne que si une relance est encore possible (sinon son avis
    # ne changerait rien, et il coûte un appel au modèle).
    if (-not $relance -and $peut -and $finale -and -not $Simuler -and -not (Est-Question-Capacite $q)) {
        $jG = Juger-Action (Sans-Annexes $q) 'Goose (commandes sur le PC)' $finale @($actions)
        if (-not $jG.ok) {
            Noter $q 'juge-action-refus-goose' $jG.raison
            $relance = @{ type = 'juge'; raison = "juge : $($jG.raison)"; message = "le juge : la réponse ne fait pas ta demande ($($jG.raison)) ; je relance Goose."
                          incident = "le juge a refusé la réponse : $($jG.raison)"; consigne = (Consigne-Relance-Juge $q) }
        }
    }
    # La décision unique du surveillant
    if ($relance) {
        if ($peut) { if (-not $relance.fiche) { $relance.fiche = $Fiche }; Relancer-Goose $relance.consigne $relance $modele $relance.fiche $PourHistorique; return }
        if ($relance.incident) { Noter-Incident "$($relance.incident) (pas de relance : déjà une relance ou budget atteint)" }
        Etape-Parcours 'relance-refusee' @{ type = $relance.type; raison = $relance.raison; verdict = 'refusée' }
        if ($script:modeProjet) { $relance = $null }   # mode projet : la preuve de l'étape dira si c'est fait, pas de note en plus
    }
    if ($relance) {
        $horsB = Budget-Depasse
        $pourquoiPas = if ($horsB) { "je ne relance pas : $horsB" } else { "j'ai déjà relancé une fois pour cette demande" }
        $script:noteSurveillant = "(Attention, vérifié par oOTA : $($relance.raison). $($pourquoiPas.Substring(0,1).ToUpper() + $pourquoiPas.Substring(1)) : je m'arrête là, ce point n'est donc peut-être pas fait. Dis-moi si tu veux que je reprenne autrement.)"
    }
    # 15/11 (points 9 et 20) : on affiche la réponse finale seule, mise en forme, et c'est ELLE qui va dans l'historique
    # (avant : les 1500 derniers caractères bruts, avec la liste « dir », les commandes et « Exceeded auto-compact… »).
    # tutoiement imposé (point 3), en dehors des blocs de code
    $finale = (([regex]::Split($finale, '(```[\s\S]*?```)')) | ForEach-Object { if ($_.StartsWith('```')) { $_ } else { Tutoyer $_ } }) -join ''
    $finale = Sans-Consigne-Recopiee $finale ([string]$argGoose)   # n°210
    # 09/12/2026 (essai en vrai, point 4) : « Mon capitaine, » seul, 3 fois : une réponse vide ou réduite à l'accroche est remplacée
    # par ce que les commandes ont donné (bilan, ou le dernier résultat tel quel), sinon par un aveu clair
    if (Est-Reponse-Vide $finale) { $finale = Reponse-De-Secours $q @($resultatsOutils) }
    $finale = Ajouter-Capitaine $finale
    Write-Host ""; Afficher-Texte $finale
    if ($suivi.n) { Write-Host "  ($($suivi.n) commande(s) lancée(s) · !details pour voir le travail de Goose)" -ForegroundColor DarkGray }
    if ($script:noteLimite) { Write-Host "  $($script:noteLimite)" -ForegroundColor DarkCyan; $script:noteLimite = '' }
    $noteS = [string]$script:noteSurveillant; $script:noteSurveillant = ''
    if ($noteS) { Write-Host "  $noteS" -ForegroundColor Yellow }
    $q = $q -replace "(?s)\n\n\((oOTA a déjà cherché|oOTA a vérifié ton travail|Ta réponse précédente se terminait|oOTA a vérifié ta réponse).*$", ''
    if ($PourHistorique) { $q = $PourHistorique } elseif ($q -match '^TÂCHE EN COURS') { $q = $pourHisto }
    $fin = if ($finale.Length -gt 1500) { $finale.Substring(0, 1500) + ' […]' } else { $finale }
    if ($noteS) { $fin += "`n$noteS" }   # la suite de la conversation sait que ce point n'est peut-être pas fait
    [void]$historique.Add(@{ role = 'user'; content = $q }); [void]$historique.Add(@{ role = 'assistant'; content = $fin; source = 'pc' })
    # 02/12/2026 (nuit) : « je reprends une méthode qui a déjà marché : chrono.html » alors que cette page était ratée. Une demande que le
    # contrôle de fin n'a pas validée ($noteS : « ce point n'est peut-être pas fait ») n'est ni une méthode à reprendre, ni une fiche.
    if (-not $noteS) {
        Noter-Recette $q @($actions) $finale             # 17/11 : carnet des méthodes qui ont marché
        Proposer-Fiche $q $Fiche @($actions) $finale   # idée n°40 (Hermes) : en arrière-plan, la réponse est déjà affichée
    }
}
