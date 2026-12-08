# Module « juge » d'oOTA (refonte de l'aiguillage, étape I, 28/11/2026) : tout ce qui VÉRIFIE une réponse ou une action.
# Chargé par assistant.ps1 (dot-source). Garde-fous : l'auto-évolution ne peut pas modifier ces fonctions (outils\auto-evolution.ps1).
# --- Juge IA (demande de l'utilisateur, 11/11/2026) ---------------------------------------------
# Après une réponse directe, un juge vérifie qu'elle répond bien à la question. Si elle est « à côté
# de la plaque », oOTA passe tout seul au modèle au-dessus (qwen3.5:4b -> qwen3:8b -> qwen3:14b).
# Le juge est qwen3.5:4b (déjà chargé : ~2 s). En cas de doute ou d'erreur, la réponse est gardée.
# 17/11/2026 (l'utilisateur : « tu es sûr que le juge fait son boulot ? il faut activer le juge sur les actions ») : « enregistre ces
# actions dans tes paramètres » -> l'outil des réglages Windows a affiché TOUS les réglages, et personne n'a vérifié : seules les
# réponses directes étaient jugées. Ce juge regarde si ce que l'outil a FAIT correspond à ce que l'utilisateur a DEMANDÉ.
# Faux -> oOTA ne donne pas ce résultat et passe seule la main à Goose, avec la raison. En cas de doute ou d'erreur : gardé.
# Idée n°18 (17/11/2026) : préférer une vérification par le code au juge IA quand c'est possible. Le code compare la DEMANDE
# (ses verbes, sans accents) et ce que l'outil a VRAIMENT lancé (paramètres des appels réussis). Il tranche seul les cas nets :
#   - sens contraire (installer / désinstaller, activer / désactiver, monter / baisser, lancer / arrêter) -> refus sûr ;
#   - « retiens / enregistre ces actions » alors qu'un outil a agi (vraie erreur du 17/11 : l'outil des réglages a tout affiché) ;
#   - le bon réglage, dans le bon sens, ou le bon programme nommé dans la demande -> accepté sans IA (~2 s gagnées).
# Tout le reste (outils de mesure, demandes floues) -> $null : le juge IA décide, comme avant. Il ne disparaît pas : il ne sert
# plus que quand le code ne peut pas savoir.
$reglagesMots = @{
    'volume' = '\bson\b|volume'; 'muet' = 'muet|\bson\b|silence'; 'luminosite' = 'luminosit'; 'wifi' = 'wi-?fi'; 'bluetooth' = 'bluetooth'
    'point-acces' = 'point d.acces|partage de (la )?connexion|hotspot'; 'mode-avion' = 'mode avion'; 'theme' = 'theme|mode sombre|mode clair'
    'webcam' = 'webcam|camera'; 'micro' = '\bmicro'; 'notifications' = 'notification'; 'mode-jeu' = 'mode jeu'; 'localisation' = 'localisation'
    'fond-ecran' = 'fond d.ecran'; 'fichiers-caches' = 'fichiers? cach'; 'extensions' = 'extensions? (de|des) fichier'; 'veille' = 'veille'
}
function Verifier-Action([string]$q, [string]$nomOutil, $appels) {
    $d = Sans-Accents (Sans-Interpellation (Sans-Annexes $q))
    $ko = { param($r) [pscustomobject]@{ ok = $false; raison = $r; auto = $true } }
    $okR = { param($r) [pscustomobject]@{ ok = $true; raison = $r; auto = $true } }
    $appels = @($appels | Where-Object { $_ })
    if (-not $appels.Count) { return $null }
    # n°223 : la réponse est la phrase vérifiée de l'outil lui-même (reponse_verdict) : rien à juger de plus
    if ($script:reponseVerdict) { return (& $okR "phrase vérifiée par l'outil $nomOutil") }
    $verbeOn  = $d -match '\b(active[rsz]?|allume[rsz]?|mets? en marche|demarre[rsz]?)\b'
    $verbeOff = $d -match '\b(desactive[rsz]?|eteins?|eteindre|coupe[rsz]?|arrete[rsz]?)\b'
    $verbePlus  = $d -match '\b(monte[rsz]?|augmente[rsz]?|plus fort|hausse)\b'
    $verbeMoins = $d -match '\b(baisse[rsz]?|diminue[rsz]?|moins fort|reduis|reduire)\b'
    # « retiens / enregistre ces actions » : aucun outil d'action ne fait ça (l'outil des réglages avait tout affiché, 17/11)
    if ($d -match '\b(retiens|memorise[rsz]?|souviens-toi|enregistre[rsz]? (ces|cette|ca|les|l.)\s*(actions?|commandes?|reglages?|methodes?))\b') {
        return (& $ko "on demande de retenir quelque chose, l'outil $nomOutil a agi sur le PC")
    }
    # 28/11/2026 (contrôle de généralisation g14) : « laisse tomber ce rappel » -> l'outil a seulement LISTÉ les rappels (et demandé « je le
    # supprime ? »), et le juge 8B a dit « fait ». Pour tout outil : on demande d'enlever / annuler, et l'appel n'a fait que lire = pas fait.
    $veutEnlever = $d -match "\b(annule[rsz]?|supprime[rsz]?|enleve[rsz]?|efface[rsz]?|retire[rsz]?|laisse tomber|vire[rsz]?)\b|(?<!n.)\boublie[rsz]?\b"
    if ($veutEnlever -and @($appels | Where-Object { (Sans-Accents ("$($_['action'])$($_['operation'])")) -notmatch '^(liste|lister|etat|verifier|rechercher)?$' }).Count -eq 0 -and
        @($appels | Where-Object { (Sans-Accents ("$($_['action'])$($_['operation'])")) -match '^(liste|lister|etat|verifier|rechercher)$' }).Count) {
        return (& $ko "on demande d'enlever ou d'annuler, l'outil $nomOutil a seulement lu (liste / état)")
    }
    $raisons = @()
    foreach ($a in $appels) {
        $act = Sans-Accents ([string]$a['action']); $val = Sans-Accents ([string]$a['valeur']); $op = Sans-Accents ([string]$a['operation']); $nom = Sans-Accents ([string]$a['nom'])
        switch ($nomOutil) {
            'installer_logiciel' {
                if ($op -eq 'installer' -and $d -match '\bdesinstall') { return (& $ko "on demande de désinstaller, l'outil a installé") }
                if ($op -eq 'desinstaller' -and $d -notmatch '\bdesinstall|\benleve|\bsupprime|\bvire') { return (& $ko "l'outil a désinstallé sans que ce soit demandé") }
                # 22/11/2026 (test en vrai) : « désinstalle sumatrapdf » + « oui » -> désinstallé et vérifié par l'outil, mais le juge 4B
                # a dit « l'outil a installé un logiciel » et Goose a tout refait (7 min). Le code ne savait que refuser : il accepte
                # maintenant les cas sûrs (le sens de l'action correspond à la demande ; chercher / vérifier ne changent rien).
                if ($op -in 'rechercher', 'verifier', 'etat') { $raisons += "lecture ($op)"; continue }
                if ($op -eq 'desinstaller' -and $d -match '\bdesinstall|\benleve|\bsupprime|\bvire') { $raisons += "désinstallation, comme demandé" }
                elseif ($op -eq 'installer' -and $d -match '\binstall' -and $d -notmatch '\bdesinstall') { $raisons += "installation, comme demandé" }
            }
            'mesurer_fichiers' {
                # 22/11/2026 (test en vrai) : opération « dossiers » pour « ya quoi comme dossiers » refusée par le juge 4B (« l'outil
                # mesure la taille des fichiers ») -> Goose. Outil en lecture seule : l'opération qui répond aux mots de la demande suffit.
                $opM = Sans-Accents ([string]$a['operation'])
                $sens = @{ 'dossiers' = '\b(dossiers?|sous-dossiers?|y ?a quoi|il y a|contient|dedans)\b'; 'plus-gros' = '\b(gros|lourds?|volumineu\w*|grands?|place)\b'; 'compter' = '\bcombien\b'
                           'plus-recent' = '\b(recents?|derniers?|nouveaux?)\b'; 'plus-ancien' = '\bplus (anciens?|vieux)\b'; 'taille' = '\b(taille|poids|pese|place|combien de go)\b'; 'lister' = '\b(liste|lister|quels? fichiers|montre)\b'
                           'contient' = '\b(contien\w*|parlent|parle|mentionn\w*|citent|cite|on trouve|est ecrit|apparai\w*)\b' }
                if ($sens.ContainsKey($opM) -and $d -match $sens[$opM]) { $raisons += "mesure « $opM », comme demandé" }
            }
            'site_local' {
                if ($act -eq 'lancer' -and $verbeOff -and -not $verbeOn) { return (& $ko "on demande d'arrêter le site, l'outil l'a lancé") }
                if ($act -eq 'arreter' -and $d -match '\b(lance[rsz]?|demarre[rsz]?|relance[rsz]?|ouvre[rsz]?)\b' -and -not $verbeOff) { return (& $ko "on demande de lancer le site, l'outil l'a arrêté") }
                if (($act -eq 'arreter' -and $verbeOff) -or ($act -eq 'lancer' -and $d -match '\b(lance[rsz]?|demarre[rsz]?|relance[rsz]?)\b')) { $raisons += "site : $act, comme demandé" }
            }
            'ouvrir_sur_pc' {
                # 29/11/2026 (soir, cas g48) : la Calculatrice s'était ouverte, mais le juge 4B ne voyait qu'une commande et Goose en a
                # ouvert une 2e. L'outil cherche maintenant la fenêtre : « vérifié : fenêtre … à l'écran » est la preuve.
                if ($d -match '\b(ouvr\w*|lance\w*|demarre\w*|affiche\w*|montre\w*)\b' -and [string]$script:sortieOutilDerniere -match '(?m)^OUVERT : .+\(vérifié : fenêtre « (.+?) »') { $raisons += "ouvert, fenêtre « $($Matches[1]) » vue à l'écran par l'outil" }
            }
            'fermer_programme' {
                if ($act -eq 'fermer' -and $nom -and $d.Contains($nom)) { $raisons += "programme « $nom » nommé dans la demande, fermé" }
            }
            'localiser' {
                # 23/11/2026 (rejeu en vrai) : « ouvre moi le site de la sncf » -> site ouvert en 15 s (« OUVERT : https://www.sncf-connect.com/ »),
                # mais le juge 4B a lu « l'application officielle » dans la réponse et a relancé Goose. La preuve est la sortie de l'outil.
                if ($act -eq 'ouvrir' -and $d -match '\b(ouvr\w*|va sur|aller sur|affiche\w*|montre\w*|lance\w*)\b' -and [string]$script:sortieOutilDerniere -match '(?m)^OUVERT : (.+)$') { $raisons += "ouvert, prouvé par l'outil : $($Matches[1].Trim())" }
                # 28/11/2026 (soir) (plan fiabilité, étape 1, point 3) : « c'est où le dossier heretic ? » -> réponse juste, puis 16 s de juge 8B
                # pour un chemin que le code sait vérifier. Trouver un lieu : le code accepte quand le chemin existe, qu'il est du type
                # demandé (dossier / fichier) et que son nom contient un mot de la demande. Sinon le juge IA décide, comme avant.
                elseif ($act -notin 'ouvrir', 'retenir' -and [string]$script:sortieOutilDerniere -match '(?m)^MEILLEUR R\S+SULTAT : (.+?)\s{2,}\(') {
                    $lieu = $Matches[1].Trim()
                    $existe = if ($lieu -match '^https?://') { $false } elseif ($d -match '\b(dossiers?|repertoires?)\b') { Test-Path -LiteralPath $lieu -PathType Container } elseif ($d -match '\bfichiers?\b') { Test-Path -LiteralPath $lieu -PathType Leaf } else { Test-Path -LiteralPath $lieu }
                    $feuille = Sans-Accents (Split-Path $lieu -Leaf)
                    $motsQ = @([regex]::Matches($d, '[\p{L}\d]{4,}') | ForEach-Object { $_.Value } | Where-Object { $_ -notmatch '^(dossiers?|fichiers?|repertoires?|trouve\w*|cherche\w*|ou est|sont|dans|mon|sur|bureau|pour|avec|quel\w*|est-ce)$' })
                    if ($existe -and @($motsQ | Where-Object { $feuille.Contains($_) }).Count) { $raisons += "lieu trouvé, chemin vérifié par le code : $lieu" }
                }
            }
            'parametres_windows' {
                if ($act -eq 'muet') {   # sens inversé : « coupe le son » = muet on
                    if (($val -eq 'on' -and $d -match '\b(coupe[rsz]?|muet|silence|mute)\b') -or ($val -eq 'off' -and $d -match '\b(remets?|reactive[rsz]?|rallume[rsz]?|retablis)\b')) { $raisons += "son coupé / remis, comme demandé" }
                    continue
                }
                if ($val -eq 'on' -and $verbeOff -and -not $verbeOn) { return (& $ko "on demande de désactiver, l'outil a activé ($act)") }
                if ($val -eq 'off' -and $verbeOn -and -not $verbeOff) { return (& $ko "on demande d'activer, l'outil a désactivé ($act)") }
                if ($val -match '^\+' -and $verbeMoins -and -not $verbePlus) { return (& $ko "on demande de baisser, l'outil a monté ($act)") }
                if ($val -match '^-\d' -and $verbePlus -and -not $verbeMoins) { return (& $ko "on demande de monter, l'outil a baissé ($act)") }
                $mots = $reglagesMots[$act]
                $sensOk = ($val -eq 'on' -and $verbeOn) -or ($val -eq 'off' -and $verbeOff) -or ($val -match '^\+' -and $verbePlus) -or ($val -match '^-\d' -and $verbeMoins) -or ($val -match '^\d+$' -and $d -match "\b$val\b")
                if ($mots -and $d -match $mots -and $sensOk) { $raisons += "réglage $act = $val, comme demandé" }
            }
        }
    }
    # accepté sans IA seulement si CHAQUE appel a une raison sûre ; sinon le juge IA décide
    if ($raisons.Count -and $raisons.Count -eq $appels.Count) { return (& $okR ($raisons -join ' ; ')) }
    return $null
}
# --- Juge des actions, refait (refonte, étape F, 28/11/2026) ---------------------------------------------------------------
# Diagnostic du 23 au 27/11 : 24 refus sur 74 (32 %), environ la moitié à tort, et des réussites fausses validées (« dépendances
# installées » avec torch en +cpu). Cause : le 4B ne voyait ni les commandes, ni leurs sorties, ni la conversation, et n'avait que
# oui / non (une remarque ou une question jugée comme une action ratée). Maintenant :
#  - seulement pour une ACTION : une phrase classée « parler » ou « savoir » par la porte d'entrée n'est jamais jugée (rien à faire) ;
#  - il reçoit les commandes et leurs sorties, et le dernier échange ;
#  - 3 verdicts : fait / pas fait / rien à faire (seul « pas fait » refuse) ;
#  - le 8B juge (OOTA_MODELE_JUGE pour en essayer un autre), déchargé juste après son avis (sinon il chassait le 4B de la carte de 6 Go :
#    l'appel suivant au 4B prenait 100 s, mesuré le 28/11) ; le code tranche avant lui quand il peut (Verifier-Action) ;
#  - son avis n'est jamais une réponse : il va dans le dossier (étape « juge »), pas dans la conversation.
$modeleJuge = if ($env:OOTA_MODELE_JUGE) { $env:OOTA_MODELE_JUGE } else { $modele8b }
function Preuves-Pour-Juge($actions, [int]$max = 6) {
    @(@($actions) | Where-Object { $_ } | ForEach-Object { $p = ([string]$_) -split '\|', 3; if ($p.Count -ge 2 -and $p[0] -notmatch 'load_skill|todo' -and $p[1] -notmatch 'SKILL\.md') { "Commande : $(Couper ($p[1].Replace('¦', '|')) 300)`nSortie : $(if ($p.Count -ge 3) { Couper ($p[2].Trim()) 400 } else { '(aucune)' })" } } | Select-Object -Last $max) -join "`n---`n"
}
function Juger-Action([string]$q, [string]$nomOutil, [string]$rep, $actions = @()) {
    if ($script:parcours -and $script:parcours.categorie -in 'parler', 'savoir') {
        Etape-Parcours 'juge' @{ sur = $nomOutil; ok = $true; verdict = 'rien à faire'; raison = "phrase classée « $($script:parcours.categorie) » : pas une action"; sans_ia = $true }
        return [pscustomobject]@{ ok = $true; raison = 'pas une action'; verdict = 'rien à faire' }
    }
    $preuves = Preuves-Pour-Juge $actions
    $h = @($historique | Select-Object -Last 2)
    $avant = ($h | ForEach-Object { "$(if ($_.role -eq 'user') { 'Utilisateur' } else { 'Assistant' }) : $(Couper (([string]$_.content) -replace '\s+', ' ') 200)" }) -join "`n"
    $sys = "$(Maintenant) Tu vérifies le travail d'un assistant sur un PC. On te donne la DEMANDE de l'utilisateur, l'échange juste avant, l'OUTIL utilisé, les COMMANDES lancées avec leurs SORTIES, et la RÉPONSE. raison = ton avis en 5 à 15 mots (écris-le d'abord). verdict :`n- « fait » : les sorties montrent que la demande est faite, ou la réponse y répond vraiment (même un échec bien expliqué, ou une question « je le fais ? » quand l'utilisateur demandait si c'est possible) ;`n- « pas fait » : l'outil a fait AUTRE CHOSE que la demande (on demande X et il règle Y ; on demande de retenir et il affiche des réglages), ou la réponse annonce une réussite que les sorties contredisent (une erreur, une version différente de celle demandée), ou elle explique seulement comment faire sans l'avoir fait ;`n- « rien à faire » : la phrase de l'utilisateur ne demandait aucune action (une remarque, un refus, un merci, une question de connaissance).`nCrois les sorties des commandes plus que la réponse. Réponds en JSON."
    $msg = "DEMANDE : $q$(if ($avant) { "`n`nÉCHANGE JUSTE AVANT :`n$avant" })`n`nOUTIL : $nomOutil$(if ($preuves) { "`n`nCOMMANDES ET SORTIES :`n$preuves" } elseif (@($actions).Count) { "`n`nCOMMANDES ET SORTIES : aucune commande n'a regardé le PC (seule la fiche de procédure a été lue) : ce que la réponse dit du PC ne vient d'aucune mesure." })`n`nRÉPONSE : $(Couper $rep 2000)"
    try {
        $v = Envoyer @{ model = $modeleJuge; stream = $false; think = $false; keep_alive = $(if ($modeleJuge -eq $modeleRapide) { '15m' } else { 0 }); options = @{ num_ctx = $(if ($modeleJuge -eq $modeleRapide) { $ctxRapide } else { 8192 }); temperature = 0; num_predict = 120 }
            format = [ordered]@{ type = 'object'; required = @('raison', 'verdict'); properties = [ordered]@{ raison = @{ type = 'string' }; verdict = @{ type = 'string'; enum = @('fait', 'pas fait', 'rien à faire') } } }
            messages = @(@{ role = 'system'; content = $sys }, @{ role = 'user'; content = $msg }) } 90
        $j = [string]$v.message.content | ConvertFrom-Json
        $verdict = [string]$j.verdict
        if (-not $verdict -and $null -ne $j.fait_la_demande) { $verdict = if ($j.fait_la_demande -eq $false) { 'pas fait' } else { 'fait' } }   # ancien format
        if ($verdict -notin 'fait', 'pas fait', 'rien à faire') { $verdict = 'fait' }   # illisible : en cas de doute, gardé
        $ok = $verdict -ne 'pas fait'
        Etape-Parcours 'juge' @{ sur = $nomOutil; ok = $ok; verdict = $verdict; raison = [string]$j.raison }
        return [pscustomobject]@{ ok = $ok; raison = [string]$j.raison; verdict = $verdict }
    } catch { return [pscustomobject]@{ ok = $true; raison = ''; verdict = 'fait' } }
}
function Juger-Reponse([string]$q, [string]$rep, [string]$Modele = $modeleRapide) {   # -Modele : idée n°72 (banc-juge-reponses.ps1)
    $r = $rep.Trim()
    # règles sûres, sans IA
    if ($r.Length -lt 2) { return [pscustomobject]@{ ok = $false; raison = 'réponse vide'; verifier = $false } }
    if ($r -match '(?i)\beuh,? non\b|\bpardon,? (c.est|je voulais)|\bje me suis tromp') { return [pscustomobject]@{ ok = $false; raison = 'il se contredit'; verifier = $false } }
    # Nuit du 12/11 : le 4B vouvoyait (« fier de pouvoir vous aider ! Souhaitez-vous… ») et le juge laissait passer. L'utilisateur veut être tutoyé.
    if (($r -replace '`[^`]*`|"[^"]*"|«[^»]*»', '') -match '(?i)\b(vous|votre|vos|souhaitez|voulez|pouvez|d[eé]sirez)\b') { return [pscustomobject]@{ ok = $false; raison = "vouvoie l'utilisateur"; verifier = $false } }
    # Compliment adressé à oOTA (« bravo / félicitations… tu as… », sans « je / j'ai / moi ») : règles sûres, sans IA (12/11/2026).
    # Le 4B confondait « tu as créé » et « que tu aies créé » une fois sur deux.
    if ($q -notmatch '\?' -and $q -match '(?i)^\W*((salut|bonjour|coucou|bonsoir)\W+)?(f[eé]licit|bravo|merci|chapeau|bien jou|beau travail)' -and $q -notmatch "(?i)\bj.ai\b|\bje\b|\bmoi\b|\bm.a\b") {
        if ($r -match "(?i)\b[àa] toi\b|que tu aies|tu es (vraiment )?(un|une) (g[eé]nie|champion|crack)|bravo (pour|d.avoir)|f[eé]licitations (pour|d.avoir)") { return [pscustomobject]@{ ok = $false; raison = "se trompe de personne : c'est oOTA qui est félicitée"; verifier = $false } }
        if ($r -notmatch '```' -and $r -match '(?i)^\W*(mon capitaine\W+)?merci') { return [pscustomobject]@{ ok = $true; raison = 'remerciement'; verifier = $false } }
    }
    # Et l'inverse : l'utilisateur parle de CE QU'IL a fait (« j'ai réussi mon examen ») et oOTA se l'attribue (« je suis contente d'avoir réussi »)
    # (le texte cité entre guillemets ou `…` ne compte pas : « !retiens "j'ai réussi mon examen" » n'est pas oOTA qui parle d'elle)
    $rSansCitation = $r -replace '`[^`]*`|"[^"]*"|«[^»]*»', ''
    if ($q -match "(?i)\bj.ai (bien |enfin )?(r[eé]ussi|fini|termin|eu|gagn|obtenu|rang|pass)" -and $rSansCitation -match "(?i)je suis (si )?(content|contente|fier|fi[eè]re|heureux|heureuse) d.avoir|\bj.ai (bien |enfin )?(r[eé]ussi|fini|termin|rang|gagn|obtenu)") {
        return [pscustomobject]@{ ok = $false; raison = "s'attribue ce que l'utilisateur a fait"; verifier = $false }
    }
    # « Qui parle à qui » (12/11/2026) : SEULEMENT pour une remarque, un merci ou un compliment (sans « ? »).
    # Ajoutée à toutes les questions, cette règle embrouillait le 4B (« Victor Hugo, pas l'utilisateur » : faux refus).
    $regleQuiParle = ''
    if ($q -notmatch '\?' -and $q -match "(?i)f[eé]licit|bravo|merci|chapeau|bien jou|beau travail|\bj.ai\b|\b(ton|ta|tes)\b") {
        $regleQuiParle = " QUI PARLE : ici, le message de l'utilisateur est une remarque, un merci ou un compliment. Dans la QUESTION, « je, moi, j'ai, mon, ma » = l'utilisateur ; « tu, toi, ton, ta, tes » = l'assistant (oOTA, qui crée vraiment des pages, des jeux, un tableau de bord…). repond = false si la réponse se trompe de personne : elle félicite l'utilisateur pour ce que l'assistant a fait (« bravo, tu as créé le jeu » -> « bravo à toi d'avoir créé le jeu » = à côté), ou l'assistant dit avoir fait ce que l'utilisateur a fait (« j'ai rangé mon bureau » -> « j'ai bien rangé ton bureau » = à côté). Féliciter l'utilisateur pour ce que LUI a fait (« j'ai réussi », « j'ai fini ») = repond true. Un compliment adressé à l'assistant (« ton tableau de bord est super ») : un merci en retour = repond true. repond = false aussi quand la réponse refait un travail (du code, des commandes), annonce une action sur le PC ou parle d'autre chose, car rien n'est demandé."
    }
    try {
        # verifier (11/11/2026) : un fait précis douteux -> oOTA vérifie sur Internet avant de garder la réponse
        # num_ctx 16384 comme partout ailleurs pour qwen3.5:4b (idée n°19) : avec 8192, Ollama rechargeait le modèle à chaque jugement
        $v = Envoyer @{ model = $Modele; stream = $false; think = $false; options = @{ num_ctx = $(if ($Modele -eq $modeleRapide) { $ctxRapide } else { 8192 }); temperature = 0; num_predict = 160 }   # 8192 comme Repondre pour un autre modèle (le 8B à 32k déborde de la carte : 419 s)
            # raison EN PREMIER (le modèle réfléchit avant de trancher : sinon il écrivait « Canberra n'est pas la 2e ville » tout en disant que tout va bien)
            format = [ordered]@{ type = 'object'; required = @('raison', 'fait_faux', 'repond', 'verifier'); properties = [ordered]@{ raison = @{ type = 'string' }; fait_faux = @{ type = 'boolean' }; repond = @{ type = 'boolean' }; verifier = @{ type = 'boolean' } } }
            messages = @(@{ role = 'system'; content = "Tu es un juge sévère mais juste. $(Maintenant) On te donne une QUESTION et une RÉPONSE. raison = ton avis en 5 à 12 mots (écris-le d'abord). Si la réponse donne un NOMBRE (calcul, heure, durée, quantité, règle d'un sport, vitesse…), refais d'abord le calcul ou rappelle la vraie valeur dans raison (ex. « 14 h + 2 h 30 = 16 h 30, pas 17 h ») et vérifie l'unité (km/s ou km/h) : s'ils diffèrent, fait_faux = true. fait_faux = true si la réponse contient au moins un fait que tu sais faux ou que tu trouves douteux. repond = false SEULEMENT si la réponse est à côté de la plaque : elle répond à une autre question, parle d'autre chose (de l'assistant, de son fonctionnement) alors qu'on ne le lui demandait pas, se contredit, bafouille, invente visiblement (par exemple une info sur l'utilisateur), ou est sans rapport ; sinon repond = true (une réponse courte mais correcte = true).$regleQuiParle verifier = true si la réponse affirme un fait précis du monde réel (date, chiffre, classement, lieu, nom, record, population…) qui te semble faux, douteux ou inhabituel ; verifier = false pour un fait très connu et sûr (ex. Tokyo capitale du Japon), une définition, une explication générale, un conseil ou une discussion. Réponds en JSON." },
                         @{ role = 'user'; content = "QUESTION : $q`n`nRÉPONSE : $(if ($r.Length -gt 3000) { $r.Substring(0, 3000) } else { $r })" }) } 60
        $j = [string]$v.message.content | ConvertFrom-Json
        return [pscustomobject]@{ ok = [bool]$j.repond; raison = [string]$j.raison; verifier = ([bool]$j.verifier -or [bool]$j.fait_faux) }
    } catch { return [pscustomobject]@{ ok = $true; raison = ''; verifier = $false } }
}
