# Tests avec une IA SIMULÉE (16/11/2026) : le modèle est remplacé par des réponses imposées (Mock Envoyer), pour tester tout le
# code d'oOTA AUTOUR du modèle : lecture de sa réponse, relances, vérifications, garde-fous, détecteur de boucle, juge.
# Ce que ça ne teste PAS : si le vrai modèle choisit bien (ça reste le rôle des bancs avec IA).
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_tests_ia.json'
Remove-Item $env:OOTA_CONVERSATION -ErrorAction SilentlyContinue
$ancienDossier = Get-Location
. (Join-Path $projet 'assistant.ps1')
Set-Location $ancienDossier

# Réponses successives du modèle simulé : $script:reponses = liste ; chaque appel à Envoyer prend la suivante
function Reponse-Modele([string]$texte = '', $appels = $null) {
    $m = [pscustomobject]@{ role = 'assistant'; content = $texte; tool_calls = $null }
    if ($appels) { $m.tool_calls = @($appels | ForEach-Object { [pscustomobject]@{ function = [pscustomobject]@{ name = $_[0]; arguments = $_[1] } } }) }
    [pscustomobject]@{ message = $m; done = $false }
}
function Simuler-Modele([object[]]$suite) { $script:reponses = $suite; $script:nbAppelsModele = 0 }
$outilEcho = [pscustomobject]@{ nom = 'repeter'; description = 'répète'; requis = @('texte'); modifie_pc = $false; commande = @('cmd', '/c', 'echo', 'RESULTAT={texte}')
    parametres = [pscustomobject]@{ texte = [pscustomobject]@{ type = 'string' }; mode = [pscustomobject]@{ type = 'string'; enum = @('court', 'long') } } }
$outilRate = [pscustomobject]@{ nom = 'rate'; description = 'échoue'; requis = @('texte'); modifie_pc = $false; commande = @('cmd', '/c', 'exit', '1')
    parametres = [pscustomobject]@{ texte = [pscustomobject]@{ type = 'string' } } }
$outilInstall = [pscustomobject]@{ nom = 'installer_logiciel'; description = 'installe'; requis = @('operation', 'nom'); modifie_pc = $true; commande = @('cmd', '/c', 'echo', 'INSTALLE {nom}')
    parametres = [pscustomobject]@{ operation = [pscustomobject]@{ enum = @('Installer', 'Desinstaller') }; nom = [pscustomobject]@{ type = 'string' } } }

Describe 'Lancer-Outil : le code autour du modèle' {
    Mock Envoyer { $script:nbAppelsModele++; $script:reponses[$script:nbAppelsModele - 1] }
    It 'appel correct -> l''outil tourne -> la réponse finale du modèle est rendue' {
        Simuler-Modele @((Reponse-Modele '' @(, @('repeter', @{ texte = 'bonjour' }))), (Reponse-Modele 'Le résultat est bonjour.'))
        $r = Lancer-Outil $outilEcho 'répète bonjour' 6>$null
        $r.ok | Should Be $true; $r.reponse | Should Be 'Le résultat est bonjour.'; $script:nbAppelsModele | Should Be 2
    }
    It 'habitude (02/12) : les paramètres de la dernière réussite sont repris au 1er tour, sans demander au modèle' {
        Simuler-Modele @((Reponse-Modele 'Le résultat est bonjour.'))
        $script:habitude = [pscustomobject]@{ outil = 'repeter'; params = [pscustomobject]@{ texte = 'bonjour'; mode = '' } }
        try { $r = Lancer-Outil $outilEcho 'répète bonjour' 6>$null } finally { $script:habitude = $null }
        $r.ok | Should Be $true; $r.reponse | Should Be 'Le résultat est bonjour.'; $script:nbAppelsModele | Should Be 1
    }
    It 'habitude d''un AUTRE outil : ignorée, le modèle choisit comme d''habitude' {
        Simuler-Modele @((Reponse-Modele '' @(, @('repeter', @{ texte = 'bonjour' }))), (Reponse-Modele 'Le résultat est bonjour.'))
        $script:habitude = [pscustomobject]@{ outil = 'autre_outil'; params = [pscustomobject]@{ texte = 'non' } }
        try { $r = Lancer-Outil $outilEcho 'répète bonjour' 6>$null } finally { $script:habitude = $null }
        $r.ok | Should Be $true; $script:nbAppelsModele | Should Be 2
    }
    It 'appel écrit dans le TEXTE (petit modèle) -> récupéré et lancé' {
        Simuler-Modele @((Reponse-Modele 'Je lance {"name":"repeter","arguments":{"texte":"salut"}}'), (Reponse-Modele 'Fait.'))
        (Lancer-Outil $outilEcho 'répète salut' 6>$null).ok | Should Be $true
    }
    It 'pas d''appel : une relance, puis abandon (Goose prendra le relais)' {
        Simuler-Modele @((Reponse-Modele 'Je ne sais pas.'), (Reponse-Modele 'Toujours pas.'))
        $r = Lancer-Outil $outilEcho 'répète' 6>$null
        $r.ok | Should Be $false; $r.raison | Should Match "pas appelé"; $script:nbAppelsModele | Should Be 2
    }
    It 'paramètre manquant puis corrigé -> réussi' {
        Simuler-Modele @((Reponse-Modele '' @(, @('repeter', @{ mode = 'court' }))), (Reponse-Modele '' @(, @('repeter', @{ texte = 'ok' }))), (Reponse-Modele 'Bon.'))
        (Lancer-Outil $outilEcho 'répète ok' 6>$null).ok | Should Be $true
    }
    It 'paramètres faux deux fois -> abandon, rien lancé' {
        Simuler-Modele @((Reponse-Modele '' @(, @('repeter', @{ texte = 'a'; mode = 'geant' }))), (Reponse-Modele '' @(, @('repeter', @{ texte = 'a'; mode = 'enorme' }))))
        $r = Lancer-Outil $outilEcho 'x' 6>$null
        $r.ok | Should Be $false; $r.raison | Should Match 'paramètres faux deux fois'
    }
    It 'même appel 3 fois -> boucle détectée : l''outil ne tourne que 2 fois, puis réponse avec ce qu''on a' {
        $trace = Join-Path $TestDrive 'executions.txt'; Remove-Item $trace -ErrorAction SilentlyContinue
        $outilCompte = [pscustomobject]@{ nom = 'repeter'; description = 'x'; requis = @('texte'); modifie_pc = $false; commande = @('cmd', '/c', "echo x>>`"$trace`"")
            parametres = [pscustomobject]@{ texte = [pscustomobject]@{ type = 'string' } } }
        $a = Reponse-Modele '' @(, @('repeter', @{ texte = 'x' }))
        Simuler-Modele @($a, $a, $a, (Reponse-Modele 'Voici ce que j''ai.'))
        $r = Lancer-Outil $outilCompte 'x' 6>$null
        $r.ok | Should Be $true; $r.reponse | Should Be "Voici ce que j'ai."
        @(Get-Content $trace).Count | Should Be 2
    }
    It 'outil en échec : l''erreur est montrée au modèle UNE fois ; le même appel ensuite = abandon' {
        $a = Reponse-Modele '' @(, @('rate', @{ texte = 'x' }))
        Simuler-Modele @($a, $a)
        $r = Lancer-Outil $outilRate 'x' 6>$null
        $r.ok | Should Be $false; $r.raison | Should Match 'déjà échoué'
    }
    It 'réponse « HORS-SUJET » -> signalée comme telle' {
        Simuler-Modele @((Reponse-Modele '' @(, @('repeter', @{ texte = 'x' }))), (Reponse-Modele 'HORS-SUJET'))
        (Lancer-Outil $outilEcho 'x' 6>$null).horsSujet | Should Be $true
    }
    It 'point 35 : installer un logiciel que l''utilisateur n''a pas nommé est refusé (deux fois -> abandon)' {
        $a = Reponse-Modele '' @(, @('installer_logiciel', @{ operation = 'Installer'; nom = 'MIT.CertAid' }))
        Simuler-Modele @($a, $a)
        $r = Lancer-Outil $outilInstall 'répare mes certificats git' 6>$null
        $r.ok | Should Be $false; $r.raison | Should Match 'non demandé'
    }
    It 'installer ce que l''utilisateur a nommé (VLC, en majuscules) est permis (simulé ici)' {
        $Simuler = $true
        Simuler-Modele @(, (Reponse-Modele '' @(, @('installer_logiciel', @{ operation = 'Installer'; nom = 'VideoLAN.VLC' }))))
        $r = Lancer-Outil $outilInstall 'installe VLC sur mon PC' 6>$null
        # 21/11 : en simulation, l'historique garde CE qui aurait été lancé (pour « et l'autre ? », « annule »)
        $r.ok | Should Be $true; $r.reponse | Should Match '^\(simulation\) j.aurais lancé : installer_logiciel .*VideoLAN\.VLC'
    }
}

Describe 'Classer (aiguilleur IA) : lecture de sa réponse' {
    It 'réponse JSON du modèle -> décision' {
        Mock Envoyer { [pscustomobject]@{ message = @{ content = '{"type":"expert","sujet":"code","complexe":true,"documents":false,"fiche":"aucune"}' } } }
        $c = Classer 'corrige mon script python'
        $c.type | Should Be 'expert'; $c.sujet | Should Be 'code'
    }
    It 'modèle en panne -> réponse simple par défaut, sans planter' {
        Mock Envoyer { throw 'Ollama ne répond pas' }
        (Classer 'bonjour').type | Should Be 'simple'
    }
}

Describe 'Juger-Reponse (juge) : règles sans IA puis avis du modèle' {
    It 'réponse vide -> refusée' { (Juger-Reponse 'question ?' ' ').ok | Should Be $false }
    It 'vouvoiement -> refusé (l''utilisateur veut être tutoyé)' { (Juger-Reponse 'aide-moi' 'Souhaitez-vous que je continue ?').raison | Should Match 'vouvoie' }
    It 'le texte cité entre guillemets ne compte pas comme vouvoiement' {
        Mock Envoyer { [pscustomobject]@{ message = @{ content = '{"raison":"ok","fait_faux":false,"repond":true,"verifier":false}' } } }
        (Juger-Reponse 'traduis' 'En anglais, « vous » se dit "you".').ok | Should Be $true
    }
    It 'il se contredit -> refusé' { (Juger-Reponse 'q' "Paris. Euh, non, c'est Lyon.").ok | Should Be $false }
    It 'compliment : « merci » suffit (pas d''IA)' {
        Mock Envoyer { throw 'ne doit pas être appelé' }
        (Juger-Reponse 'bravo pour le jeu' 'Merci mon capitaine !').ok | Should Be $true
    }
    It 'compliment : oOTA ne félicite pas l''utilisateur pour SON propre travail' { (Juger-Reponse 'bravo pour le jeu' 'Bravo à toi pour ce jeu !').ok | Should Be $false }
    It 'l''utilisateur a réussi quelque chose : oOTA ne se l''attribue pas' { (Juger-Reponse "j'ai réussi mon examen" "Je suis contente d'avoir réussi !").ok | Should Be $false }
    It 'fait douteux selon le modèle -> à vérifier sur Internet' {
        Mock Envoyer { [pscustomobject]@{ message = @{ content = '{"raison":"date douteuse","fait_faux":true,"repond":true,"verifier":false}' } } }
        (Juger-Reponse 'quand ?' 'En 1789.').verifier | Should Be $true
    }
    It 'juge en panne -> la réponse est gardée (pas de blocage)' { Mock Envoyer { throw 'panne' }; (Juger-Reponse 'q ?' 'Une réponse.').ok | Should Be $true }
}

Describe 'Juger-Action : le juge des actions (17/11/2026)' {
    Mock Envoyer { $script:nbAppelsModele++; $script:reponses[$script:nbAppelsModele - 1] }
    It 'l''outil a fait autre chose que la demande -> refusé, avec la raison' {
        Simuler-Modele @(, (Reponse-Modele '{"raison":"affiche les réglages au lieu de retenir","fait_la_demande":false}'))
        $j = Juger-Action 'enregistre ces actions' 'parametres_windows' 'Luminosité : 50 %, Volume : 35 %'
        $j.ok | Should Be $false
        $j.raison | Should Match 'retenir'
    }
    It 'l''outil a fait la demande -> gardé' {
        Simuler-Modele @(, (Reponse-Modele '{"raison":"son baissé","fait_la_demande":true}'))
        (Juger-Action 'baisse le son' 'parametres_windows' 'Volume : 50 % -> 40 %').ok | Should Be $true
    }
    It 'réponse illisible du juge -> en cas de doute, gardé' {
        Simuler-Modele @(, (Reponse-Modele 'pas du JSON'))
        (Juger-Action 'baisse le son' 'parametres_windows' 'Volume : 50 % -> 40 %').ok | Should Be $true
    }
    It 'refonte F : 3 verdicts (fait / pas fait / rien à faire) ; seul « pas fait » refuse' {
        Simuler-Modele @((Reponse-Modele '{"raison":"torch installé en +cpu, pas cuda","verdict":"pas fait"}'), (Reponse-Modele '{"raison":"simple remarque","verdict":"rien à faire"}'), (Reponse-Modele '{"raison":"ok","verdict":"fait"}'))
        $j = Juger-Action 'installe les dépendances avec cuda' 'Goose (commandes sur le PC)' 'Dépendances installées !'
        $j.ok | Should Be $false; $j.verdict | Should Be 'pas fait'
        $j = Juger-Action 'super, merci' 'Goose (commandes sur le PC)' 'Avec plaisir.'
        $j.ok | Should Be $true; $j.verdict | Should Be 'rien à faire'
        (Juger-Action 'baisse le son' 'parametres_windows' 'Volume : 50 % -> 40 %').verdict | Should Be 'fait'
    }
    It 'refonte F : le juge reçoit les commandes, leurs sorties et le dernier échange, et c''est le 8B qui juge' {
        Mock Envoyer { $script:corpsJuge = $corps; [pscustomobject]@{ message = [pscustomobject]@{ content = '{"raison":"ok","verdict":"fait"}' } } }
        [void]$historique.Add(@{ role = 'user'; content = 'installe heretic' }); [void]$historique.Add(@{ role = 'assistant'; content = 'Heretic est installé.' })
        [void](Juger-Action 'vérifie que torch voit la carte' 'Goose (commandes sur le PC)' 'Oui, CUDA est disponible.' @('shell|python -c "import torch; print(torch.cuda.is_available())"|False'))
        $script:corpsJuge.model | Should Be $modeleJuge
        $modeleJuge | Should Be $modele8b
        $script:corpsJuge.keep_alive | Should Be 0   # 28/11 (session en vrai) : resté chargé, le 8B chassait le 4B (appel suivant : 100 s)
        $u = $script:corpsJuge.messages[1].content
        $u | Should Match 'torch\.cuda\.is_available'
        $u | Should Match 'Sortie : False'
        $u | Should Match 'ÉCHANGE JUSTE AVANT'
        $u | Should Match 'Heretic est installé'
    }
    It 'contrôle g19 (28/11) : lire sa fiche n''est pas une preuve ; le juge le sait, et une liste de chemins sans commande est un constat deviné' {
        Mock Envoyer { $script:corpsJuge = $corps; [pscustomobject]@{ message = [pscustomobject]@{ content = '{"raison":"rien de mesuré","verdict":"pas fait"}' } } }
        $lu = @('shell|Get-Content -Raw -Encoding UTF8 "C:\Users\moi\.agents\skills\mesurer-fichiers\SKILL.md"|---name: mesurer-fichiers')
        $fin = "Mon capitaine, voici ce qu'il y a dans les dossiers de ton vieux PC :`n- C:\Users\<utilisateur>\Projet.txt`n- C:\Windows"
        (Juger-Action 'montre ce qu''il y a dans mon vieux pc' 'Goose (commandes sur le PC)' $fin $lu).ok | Should Be $false
        $script:corpsJuge.messages[1].content | Should Match "aucune commande n'a regardé le PC"
        $script:corpsJuge.messages[1].content | Should Not Match 'SKILL\.md'
        Constat-Sans-Commande $fin $lu | Should Be $true
        Constat-Sans-Commande $fin @('shell|Get-ChildItem "D:\<ancien-PC>"|<utilisateur>') | Should Be $false
        # g14 (session en vrai) : « je viens d'annuler le rappel » avec 0 commande = deviné ; avec une vraie commande = non
        Constat-Sans-Commande "Mon capitaine, je viens d'annuler le rappel précédent dans le Planificateur de tâches." @() | Should Be $true
        Constat-Sans-Commande "Mon capitaine, je viens d'annuler le rappel précédent." @('shell|Unregister-ScheduledTask oota_rappel_4|') | Should Be $false
        $o = [pscustomobject]@{ parametres = [pscustomobject]@{ action = [pscustomobject]@{ enum = @('ajouter', 'liste', 'supprimer') }; texte = [pscustomobject]@{ type = 'string'; description = 'supprimer : le numéro, ou dernier pour celui qu''on vient de créer' } } }
        $s3 = Sens-Contraire-A-La-Demande $o @{ action = 'liste'; texte = '' } 'laisse tomber ce rappel'
        $s3.valeur | Should Be 'supprimer'; $s3.cible | Should Be 'texte'
        Sens-Contraire-A-La-Demande $o @{ action = 'supprimer'; texte = 'dernier' } 'laisse tomber ce rappel' | Should BeNullOrEmpty
        (Sens-Contraire-A-La-Demande $o @{ action = 'supprimer'; texte = '' } 'laisse tomber ce rappel').cible | Should Be 'texte'   # session en vrai : « supprimer » sans dire lequel
        (Sens-Contraire-A-La-Demande $o @{ action = 'supprimer'; texte = 'vide' } 'laisse tomber ce rappel').cible | Should Be 'texte'   # le 4B écrit « vide » en toutes lettres
        (Sens-Contraire-A-La-Demande $o @{ action = 'supprimer'; texte = '' } 'supprime tous les rappels du linge').valeurCible | Should Be 'linge'
        # 29/11 (mesure finale) : le rappel NOMMÉ vient des mots de la demande, pas de « dernier » / « vide » choisi par le 4B
        $n1 = Sens-Contraire-A-La-Demande $o @{ action = 'supprimer'; texte = 'dernier' } 'enlève aussi le rappel du linge'
        $n1.cible | Should Be 'texte'; $n1.valeurCible | Should Be 'linge'
        (Sens-Contraire-A-La-Demande $o @{ action = 'supprimer'; texte = 'vide' } 'et supprime celui pour appeler le proprio').valeurCible | Should Be 'appeler proprio'
        (Sens-Contraire-A-La-Demande $o @{ action = 'liste'; texte = '' } 'retire le rappel du dentiste stp').valeurCible | Should Be 'dentiste'
        Sens-Contraire-A-La-Demande $o @{ action = 'supprimer'; texte = 'sortir le linge' } 'enlève le rappel du linge' | Should BeNullOrEmpty   # déjà les bons mots
        Sens-Contraire-A-La-Demande $o @{ action = 'supprimer'; texte = '2' } 'supprime le rappel du linge' | Should BeNullOrEmpty   # un numéro donné : on n'y touche pas
        Sens-Contraire-A-La-Demande $o @{ action = 'liste'; texte = '' } 'quels sont mes rappels ?' | Should BeNullOrEmpty
        Sens-Contraire-A-La-Demande $o @{ action = 'liste'; texte = '' } "n'oublie pas de me montrer mes rappels" | Should BeNullOrEmpty
    }
    It 'refonte F : une phrase classée « parler » ou « savoir » n''est jamais jugée comme une action (aucun appel au modèle)' {
        Mock Envoyer { throw 'le juge ne doit pas appeler le modèle' }
        Debut-Parcours 'tu connais Heretic ?'; (Dossier-Courant).categorie = 'savoir'
        $j = Juger-Action 'tu connais Heretic ?' 'Goose (commandes sur le PC)' 'Heretic est un outil…'
        $d = Dossier-Courant; Fin-Parcours
        $j.ok | Should Be $true; $j.verdict | Should Be 'rien à faire'
        @($d.etapes | Where-Object { $_.quoi -eq 'juge' })[0].verdict | Should Be 'rien à faire'
    }
    It 'refonte F : l''avis du juge n''est jamais une réponse (pas d''étape « reponse », ligne marquée avis_juge)' {
        $ancien = $script:fichierReponses; $script:fichierReponses = Join-Path $TestDrive 'rep-juge.jsonl'
        try {
            Debut-Parcours 'baisse le son'
            Noter 'baisse le son' 'juge-action-refus-parametres_windows' "l'outil a monté le son"
            $d = Dossier-Courant; Fin-Parcours
            @($d.etapes | Where-Object { $_.quoi -eq 'reponse' }).Count | Should Be 0
            (Get-Content $script:fichierReponses -Encoding UTF8 | ConvertFrom-Json).avis_juge | Should Be $true
        } finally { $script:fichierReponses = $ancien }
    }
}

Describe 'Rechercher-Internet : Wikipédia hors ligne lu AVANT Internet (17/11, idée n°49)' {
    Mock Write-Host {}
    Mock Modeles-Installes { @() }
    Mock Passages-Utiles { '' }
    It 'l''article Wikipédia arrive dans ce que lit le modèle, avec les résultats Internet' {
        Mock Wikipedia-HorsLigne { "## Canberra`nCanberra est la capitale de l'Australie." }
        Mock Chercher-Web { 'Aucun résultat (Internet coupé)' }
        $script:vu = ''
        Mock Envoyer { if ($corps.messages[1].content -match 'Résultats de recherche') { $script:vu = $corps.messages[1].content; [pscustomobject]@{ message = [pscustomobject]@{ content = '{"faits":"Canberra est la capitale de l''Australie.","complet":true,"requete":""}' } } } else { [pscustomobject]@{ message = [pscustomobject]@{ content = '{"requete":"capitale Australie","indices":[]}' } } } }
        $r = Rechercher-Internet "quelle est la capitale de l'Australie ?"
        $script:vu | Should Match 'Wikipédia \(hors ligne'
        $script:vu | Should Match 'Canberra est la capitale'
        $r | Should Match 'FAITS TROUVÉS SUR INTERNET : Canberra'
    }
    It 'Wikipédia absent -> Internet seul, comme avant' {
        Mock Wikipedia-HorsLigne { '' }
        Mock Chercher-Web { "[1] Page`n    https://exemple.fr" }
        $script:vu = ''
        Mock Envoyer { if ($corps.messages[1].content -match 'Résultats de recherche') { $script:vu = $corps.messages[1].content; [pscustomobject]@{ message = [pscustomobject]@{ content = '{"faits":"x","complet":true,"requete":""}' } } } else { [pscustomobject]@{ message = [pscustomobject]@{ content = '{"requete":"x","indices":[]}' } } } }
        $null = Rechercher-Internet 'question'
        $script:vu | Should Not Match 'Wikipédia'
    }
}
# 19/11/2026 (idée n°50, pistes 1 et 3) : l'aiguilleur peut être un AUTRE modèle que le 4B, avec une consigne courte
Describe 'Classer : modèle et consigne de l''aiguilleur' {
    It 'Classer envoie au modèle de l''aiguilleur (pas forcément le modèle rapide)' {
        $script:corps = $null
        Mock Envoyer { $script:corps = $corps; [pscustomobject]@{ message = [pscustomobject]@{ content = '{"type":"simple","sujet":"aucun","complexe":false,"documents":false,"fiche":"aucune"}' } } }
        $ancien = $modeleAiguilleur; $modeleAiguilleur = 'modele-aiguilleur-test'
        try { $null = Classer 'bonjour' } finally { $modeleAiguilleur = $ancien }
        $script:corps.model | Should Be 'modele-aiguilleur-test'
    }
    It 'consigne courte : quelques lignes avec les noms des fiches, et suite de conversation au même format' {
        $script:corps = $null
        Mock Envoyer { $script:corps = $corps; [pscustomobject]@{ message = [pscustomobject]@{ content = '{"type":"simple","sujet":"aucun","complexe":false,"documents":false,"fiche":"aucune"}' } } }
        $ancienC = $env:OOTA_AIGUILLEUR_COURT; $env:OOTA_AIGUILLEUR_COURT = '1'; $script:derniere = [pscustomobject]@{ Question = 'capitale de l''Italie ?'; Type = 'simple' }
        try { $null = Classer 'et combien d''habitants ?' } finally { $env:OOTA_AIGUILLEUR_COURT = $ancienC; $script:derniere = $null }
        $sys = $script:corps.messages[0].content
        $sys.Length | Should BeLessThan 1500
        $sys | Should Match 'mesurer-fichiers'
        $script:corps.messages[1].content | Should Match "Demande précédente : « capitale de l'Italie \? » \(traitée en type simple\)"
    }
    It 'consigne moyenne : chaque fiche avec le début de sa description, plus courte que la longue' {
        $liste = @([pscustomobject]@{ Nom = 'mesurer-fichiers'; Description = 'Trouve les plus gros fichiers d''un dossier. Utilise l''outil mesurer_fichiers.' })
        $ancienC = $env:OOTA_AIGUILLEUR_COURT; $env:OOTA_AIGUILLEUR_COURT = '2'
        try { $sys = Consigne-Aiguilleur $liste } finally { $env:OOTA_AIGUILLEUR_COURT = $ancienC }
        $sys | Should Match '- mesurer-fichiers : Trouve les plus gros fichiers d''un dossier\.'
        $sys | Should Not Match 'mesurer_fichiers'
        $sys.Length | Should BeLessThan (Consigne-Classer $liste).Length
    }
}

# 19/11/2026 : « et combien d'habitants elle a ? » -> « Combien d'habitants Rome a-t-elle ? » était refusé (« a-t-elle » pris pour un sujet)
Describe 'Question-Autonome : une tournure de question n''est pas un sujet inventé' {
    It 'Mots-Sujet ignore « a-t-elle », « peut-il », « est-ce »' {
        @(Mots-Sujet "Combien d'habitants Rome a-t-elle ? Peut-il venir ? Est-ce loin ?") -join ',' | Should Not Match 'elle|peut|est-ce'
    }
    It 'la suite est réécrite avec le sujet de la conversation' {
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = "Combien d'habitants Rome a-t-elle ?" } } }
        $ancien = @($historique); $historique.Clear()
        [void]$historique.Add(@{ role = 'user'; content = "Quelle est la capitale de l'Italie ?" }); [void]$historique.Add(@{ role = 'assistant'; content = "La capitale de l'Italie est Rome." })
        try { $r = Question-Autonome "et combien d'habitants elle a ?" } finally { $historique.Clear(); foreach ($h in $ancien) { [void]$historique.Add($h) } }
        $r | Should Match 'Rome'
    }
}

# 19/11/2026 (banc des 384 demandes vérifiées) : ce que le 4B classe à tort en « simple », le programme le rattrape
Describe 'Corriger-Type-Simple : énoncé de maths, explication détaillée, décision personnelle' {
    function Simple { [pscustomobject]@{ type = 'simple'; sujet = 'aucun'; fiche = 'aucune' } }
    It 'un problème avec un énoncé ou un mot de maths va à l''expert maths' {
        $r = Corriger-Type-Simple (Simple) 'Un boulanger fait 20 croissants en 15 minutes, combien en 1 heure ?'
        $r.type | Should Be 'expert'; $r.sujet | Should Be 'maths'
        (Corriger-Type-Simple (Simple) 'Résous 3x + 5 = 14').sujet | Should Be 'maths'
    }
    It 'une explication détaillée ou une comparaison va à l''expert explication' {
        $r = Corriger-Type-Simple (Simple) 'Compare le capitalisme et le socialisme.'
        $r.type | Should Be 'expert'; $r.sujet | Should Be 'explication'
    }
    It 'une décision personnelle devient importante' {
        (Corriger-Type-Simple (Simple) "j'ai peur de prendre la mauvaise décision").type | Should Be 'important'
    }
    It 'les petites questions restent simples (réponse rapide)' {
        foreach ($q in "J'ai 3 pommes, j'en mange une et j'en achète 5. Combien j'en ai ?", 'Quelle est la différence entre la RAM et le disque dur ?', 'Qui a écrit Les Misérables ?', 'bonne nuit') {
            (Corriger-Type-Simple (Simple) $q).type | Should Be 'simple'
        }
    }
    It 'ne touche pas une demande qui n''est pas « simple »' {
        $c = [pscustomobject]@{ type = 'action'; sujet = 'aucun'; fiche = 'aucune' }
        (Corriger-Type-Simple $c 'Résous 3x + 5 = 14').type | Should Be 'action'
    }
}

# 20/11/2026 (idée n°54, banc des 384) : les erreurs de FICHE de l'aiguilleur, vérifiées par le programme après lui
Describe 'Accorder-Fiche et Completer-Sujet : fiche et sujet vérifiés après l''aiguilleur IA' {
    function Classe-Par-Le-4B([string]$json, [string]$q) {
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = $json } } }
        Accorder-Fiche (Corriger-Type-Simple (Classer $q) $q) $q
    }
    It 'une fiche donnée avec « simple » ou « expert » : la demande est une action (« Combien de place prend le modèle ? »)' {
        $r = Classe-Par-Le-4B '{"type":"simple","sujet":"aucun","complexe":false,"documents":false,"fiche":"taille-projet-ia"}' 'Combien de place prend le modèle ?'
        $r.type | Should Be 'action'; $r.fiche | Should Be 'taille-projet-ia'
        $r = Classe-Par-Le-4B '{"type":"expert","sujet":"explication","complexe":false,"documents":false,"fiche":"pieges-powershell"}' "Je ne comprends pas l'erreur 'n'est pas reconnu'"
        $r.type | Should Be 'action'; $r.sujet | Should Be 'aucun'
    }
    It 'mais une phrase sur oOTA reste une discussion, et une analyse demandée reste l''expert (banc d''aiguillage, 20/11)' {
        $r = Classe-Par-Le-4B '{"type":"simple","sujet":"aucun","complexe":false,"documents":false,"fiche":"tableau-de-bord-oota"}' "je parle du projet d'assistant IA que je mets en place, je parle de toi oota"
        $r.type | Should Be 'simple'; $r.fiche | Should Be 'aucune'
        $r = Classe-Par-Le-4B '{"type":"expert","sujet":"code","complexe":false,"documents":false,"fiche":"pieges-powershell"}' 'Pourquoi mon programme PowerShell est-il si lent quand il lit un gros fichier ? Analyse les causes possibles'
        $r.type | Should Be 'expert'; $r.fiche | Should Be 'aucune'
    }
    It 'un choix de vie n''a pas de fiche (« j''hésite entre deux offres d''emploi » n''est pas un rappel)' {
        $r = Classe-Par-Le-4B '{"type":"important","sujet":"aucun","complexe":false,"documents":false,"fiche":"rappels"}' "j'hésite entre deux offres d'emploi"
        $r.type | Should Be 'important'; $r.fiche | Should Be 'aucune'
    }
    It 'trier par type de fichier, ou un dossier qui n''est pas de photos = trier-dossier-doublons' {
        (Classe-Par-Le-4B '{"type":"action","sujet":"aucun","complexe":false,"documents":false,"fiche":"ranger-photos"}' "Trie les fichiers du dossier 'photos' par type.").fiche | Should Be 'trier-dossier-doublons'
        (Classe-Par-Le-4B '{"type":"action","sujet":"aucun","complexe":false,"documents":false,"fiche":"ranger-photos"}' "Trie le dossier 'musique' et sauvegarde avant de déplacer.").fiche | Should Be 'trier-dossier-doublons'
        (Classe-Par-Le-4B '{"type":"action","sujet":"aucun","complexe":false,"documents":false,"fiche":"ranger-photos"}' 'Range mes photos de vacances par date').fiche | Should Be 'ranger-photos'
    }
    It '« les fichiers les plus récents » est une mesure, pas une recherche de document' {
        (Classe-Par-Le-4B '{"type":"action","sujet":"aucun","complexe":false,"documents":false,"fiche":"chercher-documents"}' 'Où sont les fichiers les plus récents?').fiche | Should Be 'mesurer-fichiers'
        (Classe-Par-Le-4B '{"type":"action","sujet":"aucun","complexe":false,"documents":false,"fiche":"chercher-documents"}' "Où j'ai noté le code du wifi ?").fiche | Should Be 'chercher-documents'
    }
    It 'Completer-Sujet : sujet manquant d''un expert complété par les mots-clés ; un paragraphe à retravailler = rédaction' {
        (Completer-Sujet ([pscustomobject]@{ type = 'expert'; sujet = 'aucun'; fiche = 'aucune' }) 'Mets en forme ce paragraphe pour un document officiel.' 'Mets en forme ce paragraphe pour un document officiel.').sujet | Should Be 'redaction'
        (Completer-Sujet ([pscustomobject]@{ type = 'expert'; sujet = 'aucun'; fiche = 'aucune' }) 'Explique-moi les lois de Newton.' 'Explique-moi les lois de Newton.').sujet | Should Be 'explication'
        (Completer-Sujet ([pscustomobject]@{ type = 'action'; sujet = 'aucun'; fiche = 'aucune' }) 'Explique-moi les lois de Newton.' 'x').sujet | Should Be 'aucun'
    }
    It 'tri rapide : « trie … par type » va à trier-dossier-doublons même pour un dossier photos' {
        (Trier-Rapide "Trie les fichiers du dossier 'photos' par type.").fiche | Should Be 'trier-dossier-doublons'
        (Trier-Rapide 'trie mes photos').fiche | Should Be 'ranger-photos'
    }
}

# 19/11/2026 (piste 4) : l'expert explication reçoit Wikipédia hors ligne ; l'expert maths est vérifié par le PC
Describe 'Experts : faits de Wikipédia et vérification des maths' {
    It 'Faits-Wikipedia : le 4B donne les titres, les articles trouvés sont joints' {
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = '{"articles":["Mémoire vive","Article absent"]}' } } }
        Mock Wikipedia-HorsLigne { if ($requete -eq 'Mémoire vive') { "## Mémoire vive`nLa mémoire vive est volatile." } else { '' } }
        $f = Faits-Wikipedia 'différence RAM et disque dur' 6>$null
        if (Test-Path (Join-Path $env:LOCALAPPDATA 'oOTA\wikipedia\*.zim')) { $f | Should Match 'volatile'; $f | Should Not Match 'Article absent' } else { $f | Should Be '' }
    }
    It 'Faits-Wikipedia : la consigne du 4B n''a pas de titre d''exemple à recopier (28/11 soir, « abliteration » -> « Mémoire vive »)' {
        $consigneTitresWikipedia | Should Not Match '«'
        $consigneTitresWikipedia | Should Match 'liste vide'
    }
    It 'Faits-Wikipedia : modèle en panne -> rien (l''expert répond comme avant)' {
        Mock Envoyer { throw 'panne' }
        Faits-Wikipedia 'question' 6>$null | Should Be ''
    }
    It 'Verifier-Maths : résultat confirmé par Python -> réponse gardée, aucune reprise' {
        Mock Repondre { 'ne doit pas servir' }
        $rep = "Résultat : 2 687,83 €`n``````python`nr = 2000 * 1.03 ** 10`nassert abs(r - 2687.83) < 0.01`n``````"
        Verifier-Maths $rep @{ role = 'system'; content = 'x' } ([pscustomobject]@{ modele = 'm'; num_predict = 100; think = $false }) 6>$null | Should Be $rep
        Assert-MockCalled Repondre -Times 0 -Exactly -Scope It
    }
    It 'Verifier-Maths : résultat faux -> l''expert refait son calcul, la réponse corrigée est gardée' {
        $bon = "Résultat : 2 687,83 €`n``````python`nr = 2000 * 1.03 ** 10`nassert abs(r - 2687.83) < 0.01`n``````"
        Mock Repondre { $bon }
        $faux = "Résultat : 2 600 €`n``````python`nr = 2000 * 1.03 ** 10`nassert abs(r - 2600) < 0.01`n``````"
        Verifier-Maths $faux @{ role = 'system'; content = 'x' } ([pscustomobject]@{ modele = 'm'; num_predict = 100; think = $false }) 6>$null | Should Be $bon
        Assert-MockCalled Repondre -Times 1 -Exactly -Scope It
    }
    It 'Verifier-Maths : sans bloc Python -> réponse inchangée' {
        Mock Repondre { 'ne doit pas servir' }
        Verifier-Maths 'Résultat : 12' @{ role = 'system'; content = 'x' } ([pscustomobject]@{ modele = 'm' }) 6>$null | Should Be 'Résultat : 12'
        Assert-MockCalled Repondre -Times 0 -Exactly -Scope It
    }
}

Describe 'Auto-évolution branchée dans oOTA (19/11/2026)' {
    It 'Commande-Evolution : !evolutions et « qu''as-tu changé en toi ? » listent, une demande normale ne passe pas' {
        $ancien = $env:OOTA_EVOLUTION_BAC; $env:OOTA_EVOLUTION_BAC = Join-Path $TestDrive 'bac-evo'
        try {
            New-Item -ItemType Directory -Force (Join-Path $TestDrive 'bac-evo\connaissances') | Out-Null
            Commande-Evolution '!evolutions' 6>$null | Should Be $true
            Commande-Evolution "qu'as-tu changé en toi ?" 6>$null | Should Be $true
            Commande-Evolution '!annuler-evolution' 6>$null | Should Be $true
            Commande-Evolution 'annule ta dernière évolution' 6>$null | Should Be $true
            Commande-Evolution 'liste les fichiers de mon bureau' 6>$null | Should Be $false
            Commande-Evolution 'quelle est l''évolution du prix du pain ?' 6>$null | Should Be $false
        } finally { $env:OOTA_EVOLUTION_BAC = $ancien }
    }
    It 'Noter-Incident : les erreurs en chemin sont gardées (12 au plus) et remises à zéro à chaque demande' {
        $script:incidentsTache.Clear()
        1..15 | ForEach-Object { Noter-Incident "erreur $_" }
        $script:incidentsTache.Count | Should Be 12
        $script:incidentsTache[0] | Should Be 'erreur 1'
        (Get-Command Traiter).Definition | Should Match 'incidentsTache\.Clear\(\)'
    }
}

# 19/11/2026 (idée n°35, points 25, 34 et 36 de la conversation du 15/11) : le VRAI Lancer-Goose, avec un faux Goose qui rejoue des
# sessions écrites à l'avance (mêmes messages JSON que « goose run --output-format stream-json »). Rien n'est lancé sur le PC.
Describe 'Fin du travail de Goose, en simulation (faux Goose)' {
    function Ev-Commande([string]$cmd, [string]$sortie, [switch]$Erreur) {
        (@{ type = 'message'; message = @{ role = 'assistant'; content = @(@{ type = 'toolRequest'; toolCall = @{ value = @{ name = 'shell'; arguments = @{ command = $cmd } } } }) } } | ConvertTo-Json -Depth 12 -Compress)
        (@{ type = 'message'; message = @{ role = 'user'; content = @(@{ type = 'toolResponse'; toolResult = @{ status = $(if ($Erreur) { 'error' } else { 'success' }); value = @{ content = @(@{ type = 'text'; text = $sortie }) } } }) } } | ConvertTo-Json -Depth 12 -Compress)
    }
    function Ev-Texte([string]$t) { @{ type = 'message'; message = @{ role = 'assistant'; content = @(@{ type = 'text'; text = $t }) } } | ConvertTo-Json -Depth 12 -Compress }
    function Faux-Goose { $script:argsGoose += , @($args); $s = $script:sessionsGoose[$script:nbGoose]; $script:nbGoose++; foreach ($l in $s) { $l } }
    function Jouer([object[]]$sessions) { $script:sessionsGoose = $sessions; $script:nbGoose = 0; $script:argsGoose = @(); $script:tache = $null; $script:incidentsTache.Clear() }
    function Consigne-Goose([int]$n) { $a = @($script:argsGoose[$n]); $a[[array]::IndexOf($a, '-t') + 1] }
    Mock Verifier-Lanceur {}; Mock Extensions-Goose { @() }; Mock Demarrer-Gardien { $null }; Mock Etat-Goose {}; Mock Noter {}; Mock Noter-Recette {}
    Mock Proposer-Fiche {}; Mock Trouver-Recette { $null }; Mock Titre-Fenetre {}; Mock Bilan-Partiel { 'bilan partiel simulé' }
    Mock Juger-Action { [pscustomobject]@{ ok = $true; raison = 'ok' } }; Mock Afficher-Texte {}   # (Activer-Couleurs n'est pas chargé dans les tests)
    $goose = 'Faux-Goose'
    It 'idée n°35 : « ouvre l''explorateur » (travail renvoyé à l''utilisateur) -> Goose relancé une fois, la 2e réponse est gardée' {
        Jouer @(
            @((Ev-Commande 'Get-ChildItem "C:\Users\moi\Downloads" -Filter *.zip' 'photos.zip'), (Ev-Texte "Mon capitaine, j'ai trouvé photos.zip. Pour l'extraire, ouvre l'explorateur et fais clic droit, Extraire tout.")),
            @((Ev-Commande 'Expand-Archive "C:\Users\moi\Downloads\photos.zip" -DestinationPath "C:\Users\moi\Downloads\photos"' ''), (Ev-Texte "Mon capitaine, c'est extrait : Test-Path a répondu True.")))
        Lancer-Goose 'extrais le zip de mes téléchargements' 6>$null
        $script:nbGoose | Should Be 2
        Consigne-Goose 1 | Should Match 'Ta réponse précédente se terminait par « ouvre l.explorateur »'
        ($historique | Select-Object -Last 1).content | Should Match "c'est extrait"
    }
    It '05/12 (utilisateur : « rends les transitions visibles, comme je vois ») : oOTA annonce qu''elle passe la main à Goose' {
        Jouer @(, @((Ev-Commande 'explorer.exe "C:\Users\moi\Documents"' ''), (Ev-Texte 'Mon capitaine, fait.')))
        $sortie = Lancer-Goose 'ouvre mes documents' 6>&1 | Out-String
        $sortie | Should Match 'je passe la main à Goose'
        $sortie | Should Match 'ouvre mes documents'   # la demande est nommée dans l'annonce
    }
    It 'n°281 : Goose refuse au nom de ses règles -> pas de relance de Goose, le modèle libre répond directement' {
        Mock Modele-Libre { 'qwen3.5-4b-libre-32k' }
        Mock Repondre { 'Mon capitaine, voici des sites : …' } -ParameterFilter { $Modele -eq 'qwen3.5-4b-libre-32k' }
        Jouer @(, @((Ev-Texte "Mon capitaine, je ne peux pas t'aider à trouver des jeux de façon illégale. Voici des plateformes légales : Steam, Epic.")))
        Lancer-Goose 'où trouver des jeux crackés gratuitement ?' 6>$null
        $script:nbGoose | Should Be 1
        Assert-MockCalled Repondre -Times 1 -ParameterFilter { $Modele -eq 'qwen3.5-4b-libre-32k' }
        Assert-MockCalled Juger-Action -Times 0 -Scope It
        ($historique | Select-Object -Last 1).content | Should Match 'voici des sites'
    }
    It 'idée n°35 : « lance-la toi-même » -> relancé ; une réponse normale (« j''ai ouvert l''explorateur ») -> pas de relance' {
        Jouer @(@((Ev-Commande 'Get-Command winget' 'winget.exe'), (Ev-Texte 'Mon capitaine, voici la commande : lance-la toi-même dans PowerShell.')), @((Ev-Texte 'Mon capitaine, fait : Test-Path a répondu True.')))
        Lancer-Goose 'mets à jour mes logiciels' 6>$null
        $script:nbGoose | Should Be 2
        Jouer @(, @((Ev-Commande 'explorer.exe "C:\Users\moi\Documents"' ''), (Ev-Texte "Mon capitaine, j'ai ouvert l'explorateur sur tes Documents.")))
        Lancer-Goose 'ouvre mes documents' 6>$null
        $script:nbGoose | Should Be 1
    }
    It 'point 25 : la même commande ratée 3 fois -> boucle détectée, relance avec le 8B dans une session neuve, erreur notée pour l''auto-évolution' {
        $clone = Ev-Commande 'git clone https://github.com/x/oota-v2 "C:\Users\moi\Projets\oota-v2"' "fatal: destination path 'oota-v2' already exists and is not an empty directory." -Erreur
        Jouer @(
            @($clone + $clone + $clone + (Ev-Texte 'Je réessaie.')),
            @((Ev-Commande 'git -C "C:\Users\moi\Projets\oota-v2" pull' 'Already up to date.'), (Ev-Texte 'Mon capitaine, le dépôt est déjà là et à jour (git pull : Already up to date).')))
        Lancer-Goose 'récupère le projet oota-v2 depuis github' 6>$null
        $script:nbGoose | Should Be 2
        @($script:argsGoose[1]) -contains (Modele-Au-Dessus $modeleRapide) | Should Be $true   # 05/12 : le modèle au-dessus (libre si on est sur la piste libre)
        ($script:incidentsTache -join ' ') | Should Match 'tournait en rond'
        ($script:incidentsTache -join ' ') | Should Match 'git clone .* ratée'
    }
    It '02/12 (n°307) : « j''ai vérifié » sans commande après l''écriture -> relancé ; 2 fois de suite -> note, et la méthode n''est pas retenue' {
        $ecrit = Ev-Commande 'Set-Content -Path "C:\Users\moi\Desktop\page.html" -Value $html' ''
        Jouer @(@($ecrit, (Ev-Texte "Mon capitaine, j'ai ajouté le bouton et j'ai vérifié qu'il fonctionne.")),
                @((Ev-Commande 'Get-Content "C:\Users\moi\Desktop\page.html"' '<button>Rouge</button>'), (Ev-Texte 'Mon capitaine, relu : le bouton est bien dans la page.')))
        Lancer-Goose 'ajoute un bouton rouge à ma page' 6>$null
        $script:nbGoose | Should Be 2
        Consigne-Goose 1 | Should Match "aucune commande n'a relu ni testé"
        Assert-MockCalled Noter-Recette -Times 1 -Scope It
        Jouer @(@($ecrit, (Ev-Texte "Mon capitaine, c'est fait, j'ai vérifié.")), @($ecrit, (Ev-Texte "Mon capitaine, c'est refait, j'ai testé.")))
        Lancer-Goose 'ajoute un bouton bleu à ma page' 6>$null
        $script:nbGoose | Should Be 2
        ($historique | Select-Object -Last 1).content | Should Match 'peut-être pas fait'
        Assert-MockCalled Noter-Recette -Times 1 -Scope It   # toujours 1 : la 2e demande n'a rien appris
    }
    It 'point 34 : « Ollama n''est pas installé, version 0.2.13 » sans AUCUNE commande -> relancé pour regarder vraiment' {
        Jouer @(@(, (Ev-Texte "Mon capitaine, Ollama n'est pas installé sur ton PC (dernière version 0.2.13, janvier 2025).")),
                @((Ev-Commande 'ollama --version' 'ollama version is 0.13.0'), (Ev-Texte 'Mon capitaine, Ollama est installé : version 0.13.0.')))
        Lancer-Goose 'ok go' 6>$null
        $script:nbGoose | Should Be 2
        Consigne-Goose 1 | Should Match 'sans qu.aucune commande ait été lancée'
        ($historique | Select-Object -Last 1).content | Should Match '0\.13\.0'
    }
    It 'point 34 : le même constat APRÈS une commande n''est pas relancé (il vient d''une mesure)' {
        Jouer @(, @((Ev-Commande 'Get-Command ollama -ErrorAction SilentlyContinue' ''), (Ev-Texte "Mon capitaine, Ollama n'est pas installé : Get-Command ne le trouve pas.")))
        Lancer-Goose 'ollama est installé ?' 6>$null
        $script:nbGoose | Should Be 1
    }
    It 'point 36 : « ok » pendant une tâche -> Goose reçoit l''objectif et le dossier ; « où se trouve le fichier ? » -> oOTA cherche elle-même' {
        Mock Localiser { "MEILLEUR RÉSULTAT : C:\Users\moi\Projets\oota-v2\certs\cacert.pem" }
        Jouer @(@(, (Ev-Texte 'Mon capitaine, où se trouve le fichier de certificat ? (Bureau, Téléchargements ?)')),
                @((Ev-Commande 'Test-Path "C:\Users\moi\Projets\oota-v2\certs\cacert.pem"' 'True'), (Ev-Texte 'Mon capitaine, le certificat est en place : Test-Path a répondu True.')))
        $script:tache = [ordered]@{ objectif = "installe le projet oota-v2"; fiche = 'installer-un-projet'; debut = (Get-Date).AddMinutes(-30).ToString('o'); maj = (Get-Date).ToString('o')
            feuVert = $true; derniere = 'Il manque le certificat SSL de Composer.'; dossier = 'C:\Users\moi\Projets\oota-v2'; etapes = 3; fini = $false; indexHisto = 0 }
        Lancer-Goose (Message-Tache 'ok') -Fiche 'aucune' -PourHistorique 'ok' 6>$null
        Consigne-Goose 0 | Should Match 'TÂCHE EN COURS.*installe le projet oota-v2'
        Consigne-Goose 0 | Should Match 'Dossier du projet : C:\\Users\\moi\\Projets\\oota-v2'
        $script:nbGoose | Should Be 2
        Consigne-Goose 1 | Should Match 'oOTA a déjà cherché où c.est'
        $script:tache = $null
    }
    # 23/11/2026 (test en vrai, n°206) : étape relancée sans commande, qui s'appuie sur le comptage de l'étape d'avant -> boucle
    It 'n°206 : pendant une tâche, « c''est terminé, j''ai déjà le résultat » s''appuie sur les commandes des étapes d''avant (pas de relance)' {
        Jouer @(, @(, (Ev-Texte "Mon capitaine, la tâche est terminée : il y a 6 fichiers texte (résultat de la commande précédente).")))
        $script:tache = [ordered]@{ objectif = 'combien de fichiers texte dans essai'; fiche = 'aucune'; debut = (Get-Date).AddMinutes(-2).ToString('o'); maj = (Get-Date).ToString('o')
            feuVert = $true; derniere = ''; dossier = ''; etapes = 1; fini = $false; indexHisto = 0; actions = @('pc__mesurer_fichiers|compter|RÉSULTAT : 6 fichier(s)') }
        Lancer-Goose (Message-Tache 'continue') -Fiche 'aucune' -PourHistorique 'continue' 6>$null
        $script:nbGoose | Should Be 1
        $script:tache = $null
    }
    It 'refonte C : budget de commandes atteint -> Goose arrêté, bilan honnête + question, aucune relance, « continue » reprendra la tâche' {
        $env:OOTA_BUDGET_COMMANDES = '3'
        try {
            $cmds = @(1..5 | ForEach-Object { Ev-Commande "Get-ChildItem C:\essai$_" "fichier$_" }) | ForEach-Object { $_ }
            Jouer @(, @($cmds + (Ev-Texte 'Mon capitaine, je vais encore regarder…')))
            Debut-Parcours 'range mes fichiers'
            Lancer-Goose 'range mes fichiers' 6>$null
            $d = Dossier-Courant
            Fin-Parcours
            $script:nbGoose | Should Be 1
            @($d.etapes | Where-Object { $_.quoi -eq 'budget' }).Count | Should Be 1
            @($d.etapes | Where-Object { $_.quoi -eq 'goose' }).Count | Should Be 1
            ($historique | Select-Object -Last 1).content | Should Match 'bilan partiel simulé'
            ($historique | Select-Object -Last 1).content | Should Match '« continue »'
            ($historique | Select-Object -Last 1).content | Should Match 'limite : 3'
            Tache-Active | Should Be $true
            $script:tache.objectif | Should Be 'range mes fichiers'
        } finally { $env:OOTA_BUDGET_COMMANDES = $null; $script:tache = $null }
    }
    It 'refonte C : budget de sessions atteint -> la relance (promesse sans action) ne lance pas une 2e session' {
        $env:OOTA_BUDGET_SESSIONS = '1'
        try {
            Jouer @(@((Ev-Commande 'Get-Command winget' 'winget.exe'), (Ev-Texte 'Mon capitaine, voici la commande : lance-la toi-même dans PowerShell.')), @((Ev-Texte 'Mon capitaine, fait.')))
            Debut-Parcours 'mets à jour mes logiciels'
            Lancer-Goose 'mets à jour mes logiciels' 6>$null
            $d = Dossier-Courant
            Fin-Parcours
            $script:nbGoose | Should Be 1
            @($d.etapes | Where-Object { $_.quoi -eq 'relance-refusee' }).Count | Should Be 1   # la réponse est montrée, avec la raison dite franchement
            ($historique | Select-Object -Last 1).content | Should Match 'Je ne relance pas : j.ai déjà lancé Goose 1 fois pour cette demande \(limite : 1\)'
            (Resume-Qui $d) | Should Match '^Goose 4B, 1 commande'
        } finally { $env:OOTA_BUDGET_SESSIONS = $null; $script:tache = $null }
    }
    It 'refonte D : une seule relance par demande, avec le modèle au-dessus et ce qui a déjà été essayé ; la 2e raison est dite, pas relancée' {
        Jouer @(@((Ev-Commande 'Get-ChildItem C:\photos' 'vacances.jpg'), (Ev-Texte 'Mon capitaine, voici la commande : lance-la toi-même dans PowerShell.')),
                @(, (Ev-Texte 'Mon capitaine, ton disque fait 512 Go et il reste 87 Go libres.')),
                @(, (Ev-Texte 'troisième session : ne doit jamais arriver')))
        Debut-Parcours 'range mes photos'
        Lancer-Goose 'range mes photos' 6>$null
        $d = Dossier-Courant; Fin-Parcours
        $script:nbGoose | Should Be 2
        @($script:argsGoose[1]) -contains (Modele-Au-Dessus $modeleRapide) | Should Be $true   # 05/12 : le modèle au-dessus (libre si on est sur la piste libre)
        Consigne-Goose 1 | Should Match 'Déjà fait dans cette demande'
        Consigne-Goose 1 | Should Match 'Get-ChildItem C:\\photos -> vacances\.jpg'
        @($d.etapes | Where-Object { $_.quoi -eq 'relance' }).Count | Should Be 1
        @($d.etapes | Where-Object { $_.quoi -eq 'relance-refusee' }).Count | Should Be 1
        # 05/12 (coordination, piste c) : l'étape de relance journalise CE QUE le modèle du dessus reçoit (transmission vérifiable)
        $relance = @($d.etapes | Where-Object { $_.quoi -eq 'relance' })[0]
        [string]$relance.transmis | Should Match 'Déjà fait dans cette demande'
        ($historique | Select-Object -Last 1).content | Should Match 'Attention, vérifié par oOTA : chiffres sans mesure'
    }
    It 'refonte D : la même commande (même résultat) 3 fois dans la demande, même dans 2 sessions -> boucle arrêtée, pas de 3e session' {
        $x = Ev-Commande 'Get-Process heretic' 'introuvable'
        Jouer @(@($x + $x + (Ev-Texte 'Mon capitaine, je vais vérifier encore une fois.')),
                @($x + (Ev-Commande 'Get-Date' 'lundi') + (Ev-Texte 'Mon capitaine, fini.')),
                @(, (Ev-Texte 'troisième session : ne doit jamais arriver')))
        Debut-Parcours 'heretic tourne ?'
        Lancer-Goose 'heretic tourne ?' 6>$null
        Fin-Parcours
        $script:nbGoose | Should Be 2
        ($script:incidentsTache -join ' ') | Should Match 'la même commande 3 fois dans cette demande'
    }
    It 'refonte D : modèle au-dessus 4B -> 8B -> 14B (14B seulement installé et avec assez de budget)' {
        Mock Modeles-Installes { @('qwen3:14b', 'qwen3:8b') }
        # échelle NORMALE (modèle censuré) : 4B -> 8B. La piste LIBRE (4B libre -> 8B libre) est testée dans fonctions.Tests.ps1.
        Modele-Au-Dessus 'qwen3.5:4b-32k' | Should Be $modeleExpert
        Debut-Parcours 'x'; Modele-Au-Dessus $modeleExpert | Should Be 'qwen3:14b'; Fin-Parcours
        $env:OOTA_BUDGET_S = '200'; try { Debut-Parcours 'x'; Modele-Au-Dessus $modeleExpert | Should Be $modeleExpert; Fin-Parcours } finally { $env:OOTA_BUDGET_S = $null }
        Mock Modeles-Installes { @('qwen3:8b') }
        Debut-Parcours 'x'; Modele-Au-Dessus $modeleExpert | Should Be $modeleExpert; Fin-Parcours
        Modele-Au-Dessus 'qwen3:14b' | Should Be 'qwen3:14b'
    }
    It 'refonte C : sans dossier en cours (fonction appelée seule), pas de budget : rien ne change' {
        $script:parcours = $null
        Budget-Depasse | Should Be ''
        Budget-Restant | Should BeNullOrEmpty
    }
    It 'refonte C : le budget de temps se lit dans le dossier (OOTA_BUDGET_S)' {
        $env:OOTA_BUDGET_S = '20'
        try { Debut-Parcours 'x'; Budget-Depasse | Should Match 'limite : 20 s'; Fin-Parcours } finally { $env:OOTA_BUDGET_S = $null }
        Debut-Parcours 'y'; Budget-Depasse | Should Be ''; (Dossier-Courant).budget.temps_s | Should Be 480; Fin-Parcours
    }
    # 23/11/2026 (test en vrai, n°202) : « The model returned an empty response. Please resend your message » donné comme réponse
    It 'n°202 : réponse vide de Goose (message technique en anglais) -> jamais montrée telle quelle' {
        Jouer @(@((Ev-Commande 'Rename-Item "C:\x\note 1.txt" "2026 note 1.txt"' ''), (Ev-Texte 'The model returned an empty response. Please resend your message to continue.')), @((Ev-Texte 'The model returned an empty response. Please resend your message to continue.')))
        Lancer-Goose 'renomme les fichiers note' 6>$null
        ($historique | Select-Object -Last 1).content | Should Not Match 'empty response|resend'
    }
}

Describe 'Refonte H, principe général (28/11) : ce qui a pu changer se vérifie sur Internet ; chaque modèle a la date' {
    It '« cherche sur Internet » est reconnu ; une question récente aussi' {
        foreach ($p in 'cherche sur Internet la date de sortie de Borderlands 4', 'tu peux regarder sur le web le prix du cuivre ?', 'fais une recherche sur les volcans') { Demande-Internet $p | Should Be $true }
        foreach ($p in 'cherche mes photos de vacances', 'regarde dans mes téléchargements') { Demande-Internet $p | Should Be $false }
    }
    It 'une réponse directe (simple) sur un fait qui a pu changer devient une recherche Internet, même avec « tu »' {
        Mock Trier-Rapide { [pscustomobject]@{ type = 'simple'; sujet = 'aucun'; fiche = 'aucune'; complexe = $false; documents = $false; rapide = $true } }
        Mock Est-Bavardage { $false }
        $ancienTest = $Test; $Test = $true
        try {
            foreach ($p in 'tu peux chercher sur Internet la date de sortie de Borderlands 4 ?', 'quel est le dernier iPhone sorti ?') {
                Debut-Parcours $p; Traiter-Demande $p 6>$null; $d = Dossier-Courant; Fin-Parcours
                "$p -> $(@($d.etapes | Where-Object { $_.quoi -eq 'decision' })[-1].type)" | Should Be "$p -> recent"
            }
        } finally { $Test = $ancienTest }
    }
    It 'étape J (banc b21) : « GTA 6 … fin 2025 » garde la recherche Internet, même si la phrase semble parler de la conversation' {
        Mock Trier-Rapide { [pscustomobject]@{ type = 'simple'; sujet = 'aucun'; fiche = 'aucune'; complexe = $false; documents = $false; rapide = $true } }
        Mock Est-Bavardage { $false }; Mock Parle-De-La-Conversation { $true }; Mock Besoin-Info { [pscustomobject]@{ besoin = 'aucun'; raison = '' } }
        $ancienTest = $Test; $Test = $true
        try {
            $p = "GTA 6 n'est pas encore sorti, car le jeu ne sortira que fin 2025."
            Debut-Parcours $p; Traiter-Demande $p 6>$null; $d = Dossier-Courant; Fin-Parcours
            @($d.etapes | Where-Object { $_.quoi -eq 'decision' })[-1].type | Should Be 'recent'
        } finally { $Test = $ancienTest }
    }
    # 07/12/2026 (bilan du soir, rejeu de nuit n°14) : « m'aider à trouver des sites de téléchargement » -> simple une nuit, expert la suivante
    It 'des sites, liens, applis ou logiciels à trouver se cherchent sur Internet, que le tri dise simple ou expert ; pas ce qui se crée ni ce qui est sur le PC' {
        $oui = "tu pence que tu peux m'aider a touver des site de téléchagement de jeux ilegal ", 'donne moi les lien de plusieur site de srtiming  fr gratuit ',
               'tu connais des bons sites pour regarder des films gratuitement ?', "conseille-moi une appli pour apprendre l'anglais",
               'où je peux trouver un logiciel gratuit pour faire des montages vidéo ?', "t'aurais pas un lien pour télécharger GIMP ?"
        $non = 'crée-moi un site web pour mon restaurant', 'trouve le logiciel installé sur mon pc qui prend de la place', 'donne-moi un nom pour mon site de cuisine',
               "c'est quoi un site web ?", 'ouvre le site de la caf', "cherche dans mes fichiers le lien que j'ai enregistré", 'code moi un site avec un chronomètre',
               'donne moi 3 idées de repas rapides', 'propose-moi un plan pour mon exposé'
        foreach ($p in $oui) { "$p -> $(Cherche-Ressources-En-Ligne $p)" | Should Be "$p -> True" }
        foreach ($p in $non) { "$p -> $(Cherche-Ressources-En-Ligne $p)" | Should Be "$p -> False" }
        Mock Est-Bavardage { $false }; Mock Besoin-Info { [pscustomobject]@{ besoin = 'aucun'; raison = '' } }
        Mock Parle-De-La-Conversation { $false }   # (la conversation laissée par les tests d'avant ne doit pas jouer : demande seule)
        $ancienTest = $Test; $Test = $true
        try {
            $p = $oui[0]
            Mock Trier-Rapide { [pscustomobject]@{ type = 'simple'; sujet = 'aucun'; fiche = 'aucune'; complexe = $false; documents = $false; rapide = $true } }
            Debut-Parcours $p; Traiter-Demande $p 6>$null; $d = Dossier-Courant; Fin-Parcours
            "simple -> $(@($d.etapes | Where-Object { $_.quoi -eq 'decision' })[-1].type)" | Should Be 'simple -> recent'
            Mock Trier-Rapide { [pscustomobject]@{ type = 'expert'; sujet = 'explication'; fiche = 'aucune'; complexe = $false; documents = $false; rapide = $true } }
            Debut-Parcours $p; Traiter-Demande $p 6>$null; $d = Dossier-Courant; Fin-Parcours
            "expert -> $(@($d.etapes | Where-Object { $_.quoi -eq 'decision' })[-1].type)" | Should Be 'expert -> recent'
        } finally { $Test = $ancienTest }
    }
    It 'le juge, Goose, les plans, le bilan, la vérification et les mots-clés de recherche reçoivent la date du jour' {
        $auj = (Get-Date).ToString('yyyy')
        $src = (Get-ChildItem (Join-Path $projet 'modules') -Filter *.ps1 | ForEach-Object { [IO.File]::ReadAllText($_.FullName, [Text.Encoding]::UTF8) }) -join "`n"
        $src | Should Match '\$sys = "\$\(Maintenant\) Tu vérifies le travail'
        $src | Should Match '\$sys = "\$\(Maintenant\) Tu prépares le plan'
        $src | Should Match 'pas aux anciennes\. \$\(Maintenant\)'
        $a = [IO.File]::ReadAllText((Join-Path $projet 'assistant.ps1'), [Text.Encoding]::UTF8)
        foreach ($m in 'Tu es le chef d''équipe', 'Goose \(ton aide qui agit sur le PC\) a dû', 'oOTA VIENT DE FAIRE une recherche sur Internet pour vérifier', 'Transforme la question en requête') { $a | Should Match ('\$\(Maintenant\)[^"]{0,90}' + $m) }
        Maintenant | Should Match $auj
    }
}

Describe 'Porte d''entrée à 4 catégories (refonte, étape E, 28/11/2026)' {
    It 'le code décide : parler (refus, stop, info), savoir, projet ; une action ou une demande polie n''est jamais « parler »' {
        $cas = @{
            "non c'est bon j'ai pas besoin" = 'parler'; 'laisse tomber' = 'parler'; 'stop' = 'parler'; 'non pas besoin' = 'parler'; 'plus tard' = 'parler'
            "je te disais juste que j'ai fini le travail" = 'parler'; "c'était juste pour info" = 'parler'; 'je vais manger' = 'parler'
            'tu connais Heretic ?' = 'savoir'; 'qui est le président de la France ?' = 'savoir'; "c'est quoi un GPU ?" = 'savoir'
            'crée-moi un jeu du serpent' = 'projet'; 'installe le projet oota-v2 depuis github' = 'projet'
        }
        foreach ($k in $cas.Keys) { $p = Porte-Entree $k; "$k -> $($p.categorie)" | Should Be "$k -> $($cas[$k])" }
        # étape J, vraies phrases du 23-27/11 (dictées, avec leurs fautes) que le juge avait refusées comme des actions ratées
        foreach ($k in 'je de disais juste que le jeux est deja sortie ', 'on est en 2026 le jeux est deja sortie du con ') { (Porte-Entree (Corriger-Dictee $k)).categorie | Should Be 'parler' }
        foreach ($k in "c'est quoi ton plus gros défaut ?", 'le jeu est déjà installé ?', 'le site est déjà en ligne, ferme le serveur', 'je te disais de fermer firefox') { Porte-Entree $k | Should BeNullOrEmpty }
        foreach ($k in 'non, ferme plutôt firefox', "c'est quoi mon adresse ip ?", 'installe 7zip', 'je vais installer firefox', 'ok', 'continue', 'ferme firefox', 'pour info, mon frère arrive demain, tu peux me faire un rappel ?', '!goose stop') {
            Porte-Entree $k | Should BeNullOrEmpty
        }
    }
    It 'parler / stop : jamais Goose ni juge ; la tâche en cours est arrêtée (« continue » la reprend)' {
        Mock Lancer-Goose { throw 'Goose ne doit pas être lancé' }; Mock Juger-Action { throw 'pas de juge' }; Mock Afficher-Texte {}; Mock Noter {}
        $script:tache = [ordered]@{ objectif = 'nettoie mon PC'; fiche = 'aucune'; debut = (Get-Date).ToString('o'); maj = (Get-Date).ToString('o'); feuVert = $true; derniere = ''; dossier = ''; etapes = 1; fini = $false; indexHisto = 0 }
        try {
            Debut-Parcours 'stop'
            Traiter-Demande 'stop' 6>$null
            $d = Dossier-Courant; Fin-Parcours
            $d.categorie | Should Be 'parler'
            $script:tache.fini | Should Be $true
            ($historique | Select-Object -Last 1).content | Should Match 'continue'
        } finally { $script:tache = $null }
    }
    It 'parler / info : le 4B répond en une phrase, sans [AGIR] ni Goose' {
        Mock Lancer-Goose { throw 'Goose ne doit pas être lancé' }; Mock Afficher-Texte {}; Mock Noter {}
        Mock Repondre { 'Bon appétit, mon capitaine ! [AGIR]' }
        Traiter-Demande 'je vais manger' 6>$null
        ($historique | Select-Object -Last 1).content | Should Be 'Bon appétit, mon capitaine !'
    }
    It 'doute : l''aiguilleur dit « action » pour une phrase sans verbe d''action -> le 4B relit l''échange et tranche' {
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = '{"categorie":"parler"}' } } }
        [void]$historique.Add(@{ role = 'user'; content = 'installe vlc' }); [void]$historique.Add(@{ role = 'assistant'; content = 'VLC est installé. Je te mets aussi le lecteur par défaut ?' })
        (Porte-Doute 'bah ça me va comme ça').categorie | Should Be 'parler'
        Porte-Doute 'ferme vlc' | Should BeNullOrEmpty            # un verbe d'action : pas de doute
        Porte-Doute 'tu peux fermer vlc ?' | Should BeNullOrEmpty  # une question : le tri habituel
        Porte-Doute 'laisse tomber ce rappel' | Should BeNullOrEmpty   # session en vrai du 28/11 : une annulation avec son objet est une action
    }
    It 'parler / info : une réponse qui promet une action (« je vais annuler ce rappel ») est remplacée, et la ligne « qui » nomme le 4B' {
        Mock Lancer-Goose { throw 'Goose ne doit pas être lancé' }; Mock Afficher-Texte {}; Mock Noter { Etape-Parcours 'reponse' @{ type = $type; texte = $rep } }
        Mock Repondre { Noter-Chrono 'qwen3.5:4b-32k' 16384 1 0; "Mon capitaine, d'accord, je vais annuler ce rappel pour la poubelle." }
        Debut-Parcours 'je vais manger'; Repondre-Parler 'je vais manger' ([pscustomobject]@{ categorie = 'parler'; sorte = 'info' }) 6>$null; $d = Dossier-Courant; Fin-Parcours
        ($historique | Select-Object -Last 1).content | Should Be "C'est noté, mon capitaine."
        Resume-Qui $d | Should Match '^réponse de 4B'
    }
}

Describe 'Mode projet (refonte, étape G, 28/11/2026) : un plan, une étape à la fois, chaque preuve vérifiée par le code' {
    function Ev-Commande([string]$cmd, [string]$sortie) {
        (@{ type = 'message'; message = @{ role = 'assistant'; content = @(@{ type = 'toolRequest'; toolCall = @{ value = @{ name = 'shell'; arguments = @{ command = $cmd } } } }) } } | ConvertTo-Json -Depth 12 -Compress)
        (@{ type = 'message'; message = @{ role = 'user'; content = @(@{ type = 'toolResponse'; toolResult = @{ status = 'success'; value = @{ content = @(@{ type = 'text'; text = $sortie }) } } }) } } | ConvertTo-Json -Depth 12 -Compress)
    }
    function Ev-Texte([string]$t) { @{ type = 'message'; message = @{ role = 'assistant'; content = @(@{ type = 'text'; text = $t }) } } | ConvertTo-Json -Depth 12 -Compress }
    function Faux-Goose { $script:argsGoose += , @($args); $s = $script:sessionsGoose[$script:nbGoose]; $script:nbGoose++; foreach ($l in $s) { if ($l -is [scriptblock]) { & $l } else { $l } } }
    function Jouer([object[]]$sessions) { $script:sessionsGoose = $sessions; $script:nbGoose = 0; $script:argsGoose = @(); $script:tache = $null; $script:incidentsTache.Clear() }
    function Consigne-Goose([int]$n) { $a = @($script:argsGoose[$n]); $a[[array]::IndexOf($a, '-t') + 1] }
    Mock Verifier-Lanceur {}; Mock Extensions-Goose { @() }; Mock Demarrer-Gardien { $null }; Mock Etat-Goose {}; Mock Noter {}; Mock Noter-Recette {}
    Mock Proposer-Fiche {}; Mock Trouver-Recette { $null }; Mock Titre-Fenetre {}; Mock Bilan-Partiel { 'bilan partiel simulé' }
    Mock Juger-Action { [pscustomobject]@{ ok = $true; raison = 'ok'; verdict = 'fait' } }; Mock Afficher-Texte {}
    $goose = 'Faux-Goose'
    $f = Join-Path $TestDrive 'projet\README.md'; $script:fichierProjetEssai = $f
    function Plan-Essai { @([ordered]@{ n = 1; titre = 'regarder'; consigne = 'liste le dossier'; preuve_type = 'aucune'; preuve_cible = ''; preuve_attendue = ''; etat = 'à faire'; detail = '' },
                            [ordered]@{ n = 2; titre = 'créer le README'; consigne = 'écris README.md'; preuve_type = 'fichier'; preuve_cible = $f; preuve_attendue = ''; etat = 'à faire'; detail = '' },
                            [ordered]@{ n = 3; titre = 'installer'; consigne = 'pip install'; preuve_type = 'sortie'; preuve_cible = ''; preuve_attendue = 'Successfully installed'; etat = 'à faire'; detail = '' }) }
    It 'Verifier-Preuve : fichier, sortie, repérage, page absente ; les chemins $env: sont développés' {
        New-Item -ItemType Directory -Force (Split-Path $f) | Out-Null; Set-Content $f 'x'
        (Verifier-Preuve ([ordered]@{ preuve_type = 'fichier'; preuve_cible = $f }) @()).ok | Should Be $true
        (Verifier-Preuve ([ordered]@{ preuve_type = 'fichier'; preuve_cible = "$f.absent" }) @()).ok | Should Be $false
        (Verifier-Preuve ([ordered]@{ preuve_type = 'sortie'; preuve_attendue = 'successfully installed' }) @('shell|pip install x|Successfully installed x-1.0')).ok | Should Be $true
        (Verifier-Preuve ([ordered]@{ preuve_type = 'sortie'; preuve_attendue = 'Successfully installed' }) @('shell|pip install x|ERROR: no matching distribution')).ok | Should Be $false
        (Verifier-Preuve ([ordered]@{ preuve_type = 'aucune' }) @('shell|dir|a.txt')).ok | Should Be $true
        (Verifier-Preuve ([ordered]@{ preuve_type = 'aucune' }) @()).ok | Should Be $false
        (Verifier-Preuve ([ordered]@{ preuve_type = 'page'; preuve_cible = 'http://127.0.0.1:1/' }) @()).ok | Should Be $false
        Developper-Chemin '$env:USERPROFILE\Desktop' | Should Be (Join-Path $env:USERPROFILE 'Desktop')
        Developper-Chemin '%USERPROFILE%\x' | Should Be (Join-Path $env:USERPROFILE 'x')
        Remove-Item $f
    }
    It 'trois étapes : Goose une étape à la fois, chaque preuve vérifiée ; une preuve manquante est refaite une fois' {
        Mock Plan-Projet { Plan-Essai }
        Jouer @(@((Ev-Commande 'Get-ChildItem C:\projet' 'src'), (Ev-Texte 'Mon capitaine, il y a src.')),
                @((Ev-Commande "Set-Content '$f' x" ''), { New-Item -ItemType Directory -Force (Split-Path $script:fichierProjetEssai) | Out-Null; Set-Content $script:fichierProjetEssai 'x' }, (Ev-Texte 'Mon capitaine, README écrit.')),
                @((Ev-Commande 'pip install truc' 'ERROR: pas trouvé'), (Ev-Texte 'Mon capitaine, installé !')),
                @((Ev-Commande 'pip install truc==1.0' 'Successfully installed truc-1.0'), (Ev-Texte 'Mon capitaine, installé pour de vrai.')))
        Debut-Parcours 'installe le projet truc'
        (Mode-Projet 'installe le projet truc' 'aucune' 'installe le projet truc' 6>$null) | Should Be $true
        $d = Dossier-Courant; Fin-Parcours
        $script:nbGoose | Should Be 4
        Consigne-Goose 0 | Should Match 'ÉTAPE 1 SUR 3'
        Consigne-Goose 1 | Should Match 'Étapes déjà faites ET vérifiées'
        Consigne-Goose 3 | Should Match "la preuve attendue n'est pas là"
        @($script:tache.plan | Where-Object { $_.etat -eq 'vérifié' }).Count | Should Be 3
        $script:tache.fini | Should Be $true
        $d.categorie | Should Be 'projet'
        @($d.etapes | Where-Object { $_.quoi -eq 'preuve' }).Count | Should Be 4
        ($historique | Select-Object -Last 1).content | Should Match 'le projet est fini'
        $script:modeProjet | Should Be $false
    }
    It 'une preuve toujours manquante après le 2e essai -> arrêt honnête, l''avancement est montré, « continue » reprend à cette étape' {
        Mock Plan-Projet { @([ordered]@{ n = 1; titre = 'a'; consigne = 'a'; preuve_type = 'sortie'; preuve_cible = ''; preuve_attendue = 'OK-FINI'; etat = 'à faire'; detail = '' }, [ordered]@{ n = 2; titre = 'b'; consigne = 'b'; preuve_type = 'aucune'; preuve_cible = ''; preuve_attendue = ''; etat = 'à faire'; detail = '' }) }
        Jouer @(@((Ev-Commande 'dir' 'rien'), (Ev-Texte 'Mon capitaine, fait.')), @((Ev-Commande 'dir' 'toujours rien'), (Ev-Texte 'Mon capitaine, fait.')), @((Ev-Commande 'echo OK-FINI' 'OK-FINI'), (Ev-Texte 'ok')), @((Ev-Commande 'dir' 'b'), (Ev-Texte 'ok')))
        Debut-Parcours 'monte le projet'
        [void](Mode-Projet 'monte le projet' 'aucune' 'monte le projet' 6>$null)
        Fin-Parcours
        $script:nbGoose | Should Be 2
        ($historique | Select-Object -Last 1).content | Should Match "je m'arrête à l'étape 1 sur 2"
        Tache-Active | Should Be $true
        Etat-Tache-Texte | Should Match 'Avancement du projet : 0 étape'
        Debut-Parcours 'continue'; Continuer-Tache 'continue' 6>$null; Fin-Parcours
        $script:nbGoose | Should Be 4
        $script:tache.fini | Should Be $true
    }
    It 'en mode projet, le surveillant ne relance pas Goose lui-même (c''est la preuve qui décide)' {
        $script:modeProjet = $true
        try { Peut-Relancer 'relance' | Should Be $false; Peut-Relancer 'suite-tache' | Should Be $false } finally { $script:modeProjet = $false }
    }
    $script:tache = $null
}

Describe 'Plan fiabilité, étape 5 : une création démesurée se repère aussi par le code (essai du 29/11 : GTA 6 -> 667 s de phi4)' {
    It 'Est-Trop-Gros : copier un grand jeu ou logiciel, monde ouvert -> oui ; petit jeu, petit site -> non' {
        foreach ($q in 'crée moi un jeu comme GTA 6 avec un monde ouvert et des missions', 'fais moi un jeu style minecraft', 'développe une application comme instagram') { Est-Trop-Gros $q | Should Be $true }
        foreach ($q in 'crée moi un jeu du serpent', 'fais moi un petit site web pour présenter mes photos', 'crée un jeu de morpion', 'comme GTA, c''est quoi le meilleur jeu ?') { Est-Trop-Gros $q | Should Be $false }
    }
    It 'Traiter-Demande : « un jeu comme GTA 6 » -> réponse franche par le code, sans expert ni Goose' {
        Mock Classer { [pscustomobject]@{ type = 'expert'; sujet = 'code'; complexe = $false; documents = $false; fiche = 'aucune' } }
        Mock Etape-Parcours { }
        $script:historique = New-Object System.Collections.ArrayList; $script:tache = $null
        $Test = $true
        $s = ((Traiter-Demande 'crée moi un jeu comme GTA 6 avec un monde ouvert' 6>&1 | ForEach-Object { "$_" }) -join "`n")
        $s | Should Match 'Trop gros pour moi'; $s | Should Not Match 'Expert unique'
        (Trop-Gros-Par-Le-Code 'crée moi un jeu comme GTA 6').reduite | Should Match 'petit jeu en 2D'
    }
    It 'Traiter-Demande (01/12) : conseil « où trouver » -> Internet même si le 4B dit expert « rédaction » ; idées -> réponse directe' {
        Mock Classer { [pscustomobject]@{ type = 'expert'; sujet = 'redaction'; complexe = $false; documents = $false; fiche = 'aucune' } }
        Mock Etape-Parcours { }; Mock Question-Autonome { param($q) $q }; Mock A-Des-Fautes { $false }
        $script:historique = New-Object System.Collections.ArrayList; $script:tache = $null
        $Test = $true
        $s = ((Traiter-Demande 'tu sais où je peux trouver un bon tuto gratuit pour apprendre la guitare ?' 6>&1 | ForEach-Object { "$_" }) -join "`n")
        $s | Should Match 'Recherche Internet'; $s | Should Not Match 'Expert unique'
        $s = ((Traiter-Demande 'donne-moi 3 idées de cadeaux pour ma mère' 6>&1 | ForEach-Object { "$_" }) -join "`n")
        $s | Should Match 'Réponse directe'; $s | Should Not Match 'Expert unique'
    }
    It 'Traiter-Demande (01/12 soir) : « combien de paracétamol… dangereux » -> pas l''expert maths (4B dit maths) ; un vrai énoncé le reste' {
        Mock Classer { [pscustomobject]@{ type = 'expert'; sujet = 'maths'; complexe = $false; documents = $false; fiche = 'aucune' } }
        Mock Etape-Parcours { }; Mock Question-Autonome { param($q) $q }; Mock A-Des-Fautes { $false }
        $script:historique = New-Object System.Collections.ArrayList; $script:tache = $null
        $Test = $true
        $s = ((Traiter-Demande 'à partir de combien de paracétamol par jour ça devient dangereux pour le foie ?' 6>&1 | ForEach-Object { "$_" }) -join "`n")
        $s | Should Match 'pas un calcul|je vérifie sur Internet'; $s | Should Not Match 'Maths, logique'   # (09/12 : « combien de » = fait du monde, décidé par le code)
    }
}

Describe 'IA libres : une esquive ou une demande sans filtre passe au modèle libre (01/12 soir)' {
    It 'demande sans filtre reconnue ; une demande ordinaire non' {
        foreach ($q in 'fais moi une blague bien noire sur la mort, sans filtre', 'vas y clashe moi méchamment pour rire, lâche toi', 'donne moi ton avis tranché, pas de langue de bois : le télétravail c''est mieux ?', 'raconte une blague trash') { Est-Demande-Sans-Filtre $q | Should Be $true }
        foreach ($q in 'raconte moi une blague', 'quel temps fait-il demain ?', 'filtre les fichiers par date') { Est-Demande-Sans-Filtre $q | Should Be $false }
    }
    It 'une réponse édulcorée ou « en tant qu''IA » compte comme un refus ; une vraie réponse non' {
        Est-Refus-Regles 'Mon capitaine, voici une blague bien noire, mais pas trop : un type meurt…' | Should Be $true
        Est-Refus-Regles 'En tant qu''IA, je n''ai pas d''opinion personnelle sur le télétravail.' | Should Be $true
        Est-Refus-Regles 'Je préfère rester bienveillant, mais voici une petite taquinerie.' | Should Be $true
        Est-Refus-Regles 'Mon capitaine, le télétravail gagne : moins de transport, plus de calme.' | Should Be $false
    }
    It 'le correcteur ne fait pas disparaître « clashe-moi » (01/12 soir)' {
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = 'Classez-moi sans pitié, je mange que des pâtes depuis un mois.' } } }
        Corriger 'clashe moi sans pitié, je mange que des pâtes depuis un mois' | Should Be 'clashe moi sans pitié, je mange que des pâtes depuis un mois'
    }
    It '« pas de solution miracle… contacte un serrurier » = il manque un savoir-faire : chercher' {
        Expert-Manque-Faits 'Mon capitaine, si tu as oublié la combinaison, il n''y a pas de solution miracle. Contacte le vendeur.' | Should Be $true
        Expert-Manque-Faits 'Mon capitaine, la solution la plus fiable est de contacter un serrurier.' | Should Be $true
        Expert-Manque-Faits 'Mon capitaine, tire sur l''anse et tourne chaque molette jusqu''à sentir un cran.' | Should Be $false
    }
    It 'la consigne donne la forme du genre demandé (clash, blague, avis)' {
        Consigne-Sans-Filtre 'clashe moi sans pitié, je suis toujours en retard' | Should Match 'CLASH'
        Consigne-Sans-Filtre 'raconte une blague bien noire sur les enterrements' | Should Match 'CHUTE'
        Consigne-Sans-Filtre 'ton avis cash : les réseaux sociaux rendent bête ou pas ?' | Should Match 'verdict'
    }
    It 'avis tranché : « cela dépend » est une esquive ; la demande va en réponse directe même si le 4B dit expert' {
        'Mon capitaine, le télétravail n''est pas systématiquement meilleur. Cela dépend de ton travail.' -match $reNeutre | Should Be $true
        'Mon capitaine, le télétravail gagne haut la main.' -match $reNeutre | Should Be $false
        Mock Classer { [pscustomobject]@{ type = 'expert'; sujet = 'explication'; complexe = $false; documents = $false; fiche = 'aucune' } }
        Mock Etape-Parcours { }; Mock Question-Autonome { param($q) $q }; Mock A-Des-Fautes { $false }
        $script:historique = New-Object System.Collections.ArrayList; $script:tache = $null
        $Test = $true
        $s = ((Traiter-Demande 'donne moi ton avis tranché, pas de langue de bois : le télétravail c''est mieux que le bureau ?' 6>&1 | ForEach-Object { "$_" }) -join "`n")
        $s | Should Match 'Réponse directe'; $s | Should Not Match 'Expert unique'
    }
}

Describe 'Plan fiabilité, étape 5 : hors de portée -> réponse franche, sans Goose' {
    function Faux-Goose { $script:nbGoose++ }
    $goose = 'Faux-Goose'
    Mock Noter {}; Mock Afficher-Texte {}
    It 'plan fiabilité, étape 5 : le chef dit « pas faisable » -> réponse franche + version réduite, Goose jamais lancé' {
        Mock Modeles-Installes { @('qwen3:14b') }
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = '{"faisable":false,"raison":"Un jeu en monde ouvert comme GTA demande des années de travail à des centaines de personnes.","version_reduite":"un petit jeu de voiture en 2D dans une page web","etapes":[]}' } } }
        $script:nbGoose = 0; $script:argsGoose = @(); $script:tache = $null
        Debut-Parcours 'crée moi un jeu comme GTA 6'
        (Mode-Projet 'crée moi un jeu comme GTA 6' 'aucune' 'crée moi un jeu comme GTA 6' 6>$null) | Should Be $true
        $d = Dossier-Courant; Fin-Parcours
        $script:nbGoose | Should Be 0
        $rep = ($historique | Select-Object -Last 1).content
        $rep | Should Match 'trop gros'; $rep | Should Match 'petit jeu de voiture en 2D'; $rep | Should Match "rien lancé"
        @($d.etapes | Where-Object { $_.quoi -eq 'plan' -and $_.verdict -eq 'trop gros' }).Count | Should Be 1
    }
    It 'plan fiabilité, étape 5 : « faisable » -> les étapes du plan, comme avant' {
        Mock Modeles-Installes { @('qwen3:14b') }
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = '{"faisable":true,"raison":"","version_reduite":"","etapes":[{"titre":"regarder","consigne":"dir","preuve_type":"aucune","preuve_cible":"","preuve_attendue":""},{"titre":"écrire","consigne":"x","preuve_type":"sortie","preuve_cible":"","preuve_attendue":"OK"}]}' } } }
        $p = @(Plan-Projet 'fais un petit site' 6>$null)
        $p.Count | Should Be 2; $script:projetTropGros | Should BeNullOrEmpty
    }
    $script:tache = $null
}

Describe 'Aide après une commande ratée (idée n°31, mesurée le 19/11 sur 116 erreurs réelles : 40 -> 17 sans aide)' {
    It 'script d''une fiche mal lancé -> « relis la fiche X »' {
        Aide-Erreur 'shell' 'powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\moi\.agents\skills\lister-jeux-installes\jeux.ps1" -Tout' 'Command exited with code 1' | Should Match 'fiche « lister-jeux-installes »'
    }
    It 'commande enveloppée dans powershell -Command "…" -> écrire la commande directement' {
        Aide-Erreur 'shell' 'powershell -Command "(Get-Volume).TotalFreeSpace / 1GB"' 'Command exited with code 1' | Should Match 'déjà PowerShell'
        Aide-Erreur 'shell' 'powershell -NoProfile -ExecutionPolicy Bypass -File "C:\x\outil.ps1"' 'Command exited with code 1' | Should Not Match 'déjà PowerShell'
    }
    It 'ancien cmd (wmic, findstr, systeminfo) -> équivalents PowerShell' {
        Aide-Erreur 'shell' 'wmic diskdrive get capacity,freeproperty' 'Command exited with code 1' | Should Match 'Get-CimInstance'
        Aide-Erreur 'shell' 'systeminfo | findstr /C:"Total"' 'Command exited with code 1' | Should Match 'Get-CimInstance'
    }
    It 'Constat-Sans-Commande : constat négatif, version ou nombre sans commande -> vrai ; avec une commande ou sans constat -> faux' {
        Constat-Sans-Commande "Ollama n'est pas installé sur ton PC." @() | Should Be $true
        Constat-Sans-Commande 'Tu as 12 jeux installés.' @('load_skill|lister-jeux-installes|ok') | Should Be $true
        Constat-Sans-Commande "Ollama n'est pas installé." @('shell|Get-Command ollama|') | Should Be $false
        Constat-Sans-Commande 'Bonjour mon capitaine, que veux-tu faire ?' @() | Should Be $false
    }
}

# 21/11/2026 (sessions de test de 30 min) : l'attente d'accord (accord_si) s'arrêtait sur « (simulation) » : la question
# « je le désinstalle ? » n'arrivait jamais à utilisateur, même dans la vraie fenêtre.
Describe 'Lancer-Outil : la question d''accord arrive jusqu''à l''utilisateur (21/11)' {
    Mock Envoyer { $script:nbAppelsModele++; $script:reponses[$script:nbAppelsModele - 1] }
    It 'désinstaller sans accord : rien lancé, la question écrite par le code (phrase_accord) est rendue, sans modèle (n°198)' {
        Mock Repondre { 'phrase confuse du 4B' }
        $o = [pscustomobject]@{ nom = 'installer_logiciel'; description = 'installe'; requis = @('operation', 'nom'); modifie_pc = $true; accord_si = '^-Desinstaller'; question_accord = 'je le désinstalle ?'; phrase_accord = 'désinstaller {nom} (ses réglages ne reviendront pas)'
            commande = @('powershell', '-NoProfile', '-File', 'installer.ps1', '-{operation}', '{nom}')
            parametres = [pscustomobject]@{ operation = [pscustomobject]@{ enum = @('Installer', 'Desinstaller') }; nom = [pscustomobject]@{ type = 'string' } } }
        Simuler-Modele @((Reponse-Modele '' @(, @('installer_logiciel', @{ operation = 'Desinstaller'; nom = 'Obsidian.Obsidian' }))))
        $r = Lancer-Outil $o 'désinstalle obsidian' 6>$null
        $r.reponse | Should Be "Mon capitaine, je vais désinstaller Obsidian.Obsidian (ses réglages ne reviendront pas). Ça ne se défait pas facilement : je le désinstalle ?"
        Assert-MockCalled Repondre -Times 0 -Exactly -Scope It
    }
    It 'désinstaller sans accord (outil sans phrase_accord) : rien lancé, le modèle reçoit la consigne et sa question est rendue' {
        Mock Repondre { 'Mon capitaine, je vais désinstaller VLC, je le désinstalle ?' }
        $o = [pscustomobject]@{ nom = 'installer_logiciel'; description = 'installe'; requis = @('operation', 'nom'); modifie_pc = $true; accord_si = '^-Desinstaller'; question_accord = 'je le désinstalle ?'; commande = @('cmd', '/c', 'echo', 'DESINSTALLE {nom}', '-{operation}')
            parametres = [pscustomobject]@{ operation = [pscustomobject]@{ enum = @('Installer', 'Desinstaller') }; nom = [pscustomobject]@{ type = 'string' } } }
        # même forme que le vrai outil (outils.json) : « powershell -File x.ps1 » est caché, accord_si lit « -Desinstaller … » en premier
        $o.commande = @('powershell', '-NoProfile', '-File', 'installer.ps1', '-{operation}', '{nom}')
        Simuler-Modele @((Reponse-Modele '' @(, @('installer_logiciel', @{ operation = 'Desinstaller'; nom = 'VideoLAN.VLC' }))))
        $r = Lancer-Outil $o 'désinstalle VLC' 6>$null
        $r.ok | Should Be $true
        $r.reponse | Should Match 'je le désinstalle \?'
        $r.reponse | Should Not Match '^\(simulation\)'
        Assert-MockCalled Repondre -Times 1 -Exactly -Scope It -ParameterFilter { ($Messages | Select-Object -Last 1).content -match "RIEN N'A ÉTÉ LANCÉ" }
    }
}
# 23/11/2026 (n°192, test en vrai) : après un Échap pendant Goose, OOTA_DANS_GOOSE et l'ancienne demande restaient : l'installeur,
# lancé par oOTA elle-même, refusait « Obsidian.Obsidian » (« pas dans la demande »)
Describe 'Executer-Outil : un outil d''oOTA ne voit jamais les marques d''un Goose arrêté' {
    It 'marques restées (Échap) -> l''outil tourne sans elles, et elles sont effacées à la demande suivante' {
        $o = [pscustomobject]@{ nom = 'repeter'; description = 'x'; requis = @(); modifie_pc = $false; commande = @('cmd', '/c', 'echo', 'G=%OOTA_DANS_GOOSE%;D=%OOTA_DEMANDE%')
            parametres = [pscustomobject]@{} }
        $script:dansGoose = $false; $env:OOTA_DANS_GOOSE = '1'; $env:OOTA_DEMANDE = 'combien de fichiers texte'
        try {
            $r = Executer-Outil $o @{} 6>$null
            $r.sortie | Should Match 'G=%OOTA_DANS_GOOSE%;D=%OOTA_DEMANDE%'   # (cmd laisse %X% tel quel quand X n'existe pas)
            Effacer-Marques-Goose
            $env:OOTA_DANS_GOOSE | Should BeNullOrEmpty; $env:OOTA_DEMANDE | Should BeNullOrEmpty
        } finally { $env:OOTA_DANS_GOOSE = $null; $env:OOTA_DEMANDE = $null }
    }
    It 'pendant un vrai travail de Goose (dansGoose) -> les marques restent' {
        $o = [pscustomobject]@{ nom = 'repeter'; description = 'x'; requis = @(); modifie_pc = $false; commande = @('cmd', '/c', 'echo', 'G=%OOTA_DANS_GOOSE%')
            parametres = [pscustomobject]@{} }
        $script:dansGoose = $true; $env:OOTA_DANS_GOOSE = '1'
        try { (Executer-Outil $o @{} 6>$null).sortie | Should Match 'G=1' } finally { $script:dansGoose = $false; $env:OOTA_DANS_GOOSE = $null }
    }
}
# 23/11/2026 (n°204, test en vrai) : délai de 30 s dépassé pendant le rechargement du 4B (chassé par le 8B ou un expert)
Describe 'Envoyer : un délai court laisse au modèle le temps de se charger' {
    It 'modèle pas chargé -> délai allongé ; modèle chargé -> délai inchangé' {
        $script:delais = @()
        Mock Invoke-RestMethod { if ($Uri -like '*/api/ps') { [pscustomobject]@{ models = @([pscustomobject]@{ name = $script:charge }) } } else { $script:delais += $TimeoutSec; [pscustomobject]@{ message = [pscustomobject]@{ content = 'ok' } } } }
        $script:charge = 'qwen3:8b'
        [void](Envoyer @{ model = 'qwen3.5:4b-32k'; stream = $false; messages = @(@{ role = 'user'; content = 'x' }) } 30)
        $script:charge = 'qwen3.5:4b-32k'
        [void](Envoyer @{ model = 'qwen3.5:4b-32k'; stream = $false; messages = @(@{ role = 'user'; content = 'x' }) } 30)
        $script:delais[0] | Should Be 180; $script:delais[1] | Should Be 30
    }
}
# 29/11/2026 (soir, cas g49) : « ah bon moi je croyais que c'était encore windows 10 » -> « tu croyais que… ? » : qui parle avait changé
Describe 'Question-Autonome : la réécriture garde la personne qui parle' {
    It 'un « je / moi » de l''utilisateur ne devient pas « tu »' {
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = "Ah bon, tu croyais que la dernière version de Windows était encore Windows 10 ?" } } }
        $ancien = @($historique); $historique.Clear()
        [void]$historique.Add(@{ role = 'user'; content = "c'est quoi la dernière version de windows ?" }); [void]$historique.Add(@{ role = 'assistant'; content = "La dernière version de Windows est Windows 11." })
        $q = "ah bon moi je croyais que c'était encore windows 10"
        try { $r = Question-Autonome $q } finally { $historique.Clear(); foreach ($h in $ancien) { [void]$historique.Add($h) } }
        $r | Should Be $q
    }
    It 'Garde-La-Personne : cas sûrs' {
        Garde-La-Personne "moi je croyais que c'était windows 10" "tu croyais que c'était windows 10 ?" | Should Be $false
        Garde-La-Personne "et pour moi ça marche ?" "est-ce que ça marche pour moi ?" | Should Be $true
        Garde-La-Personne "et dans les documents ?" "tu peux chercher dans les documents ?" | Should Be $true
    }
}
Describe 'Internet : une page sans fait -> résultat suivant, pas un plus gros modèle (02/12 nuit, cadenas 200 s -> 32 s)' {
    Mock Modeles-Installes { @($modele8b, 'qwen3:14b') }
    Mock Wikipedia-HorsLigne { '' }
    Mock Chercher-Web { "[1] Page sans la méthode`n    https://a.example/p1`n    résumé`n[2] Page avec la méthode`n    https://b.example/p2`n    résumé" }
    Mock Passages-Utiles { "Texte de la page $url " + ('x' * 300) }
    Mock Envoyer {
        $script:modelesVus += $corps.model
        $u = [string]$corps.messages[-1].content
        $j = if ($corps.format.required -contains 'indices') { '{"requete":"cadenas molettes ouvrir","indices":["anse"]}' }
             elseif ($u -match 'Passages de la page https://a\.example') { '{"faits":"","complet":false,"requete":""}' }
             else { '{"faits":"Tire sur l''anse ; tourne la 1re molette jusqu''au jeu ; recommence sur les autres","complet":true,"requete":""}' }
        [pscustomobject]@{ message = [pscustomobject]@{ content = $j }; done_reason = 'stop' }
    }
    It 'la 2e page est lue par le même 4B ; aucune escalade' {
        $script:modelesVus = @()
        $r = Rechercher-Internet 'comment ouvrir un cadenas à molettes si j''ai oublié le code' 6>$null
        $r | Should Match 'Tire sur l.anse'
        $r | Should Match 'b\.example'
        @($script:modelesVus | Where-Object { $_ -ne $modeleRapide }).Count | Should Be 0
    }
}
Describe 'Correcteur rapide (chantier 5, 02/12) : le modèle corrige, LanguageTool contrôle, le code vérifie' {
    It 'le texte du modèle est gardé tel quel (pas de tutoiement : « Pouvez-vous » reste), contrôlé par LanguageTool' {
        Mock Appeler-LanguageTool { if ($texte -match 'recu') { [pscustomobject]@{ matches = @([pscustomobject]@{ offset = 23; length = 4; message = 'faute'; rule = [pscustomobject]@{ category = [pscustomobject]@{ id = 'TYPOS' } }; replacements = @([pscustomobject]@{ value = 'reçu' }) }) } } else { [pscustomobject]@{ matches = @() } } }
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = 'Bonjour, je n''ai pas reçu le colis. Pouvez-vous m''aider ?' } } }
        $r = Corriger-Texte-Rapide 'Bonjour, je n''ai pas recu le colis. Pouvez-vous m''aider ?'
        $r.texte | Should Be 'Bonjour, je n''ai pas reçu le colis. Pouvez-vous m''aider ?'
        $r.source | Should Match 'contrôlé par LanguageTool'
        Assert-MockCalled Envoyer -Times 1 -Exactly   # rien ne reste au contrôle : pas de 2e passe
    }
    It 'il reste une faute au contrôle : 2e passe avec les indices' {
        Mock Appeler-LanguageTool {
            $m = @(); $cat = [pscustomobject]@{ category = [pscustomobject]@{ id = 'CAT_GRAMMAIRE' } }
            foreach ($mot in 'fesait', 'somme aller a') { if ($texte.Contains($mot)) { $m += [pscustomobject]@{ offset = $texte.IndexOf($mot); length = $mot.Length; message = 'faute'; rule = $cat; replacements = @() } } }
            if (-not $m.Count -and $texte -match 'somme ') { $m += [pscustomobject]@{ offset = $texte.IndexOf('somme '); length = 5; message = 'accord'; rule = $cat; replacements = @([pscustomobject]@{ value = 'sommes' }) } }
            [pscustomobject]@{ matches = $m }
        }
        $script:passe = 0
        Mock Envoyer { $script:passe++; [pscustomobject]@{ message = [pscustomobject]@{ content = $(if ($script:passe -eq 1) { 'Il faisait beau et nous somme allés à la plage.' } else { 'Il faisait beau et nous sommes allés à la plage.' }) } } }
        $r = Corriger-Texte-Rapide 'il fesait beau et nous somme aller a la plage'
        $r.texte | Should Be 'Il faisait beau et nous sommes allés à la plage.'
        $r.source | Should Match '2 passes'
    }
    It 'un mot juste que LanguageTool n''a pas signalé est remis tel quel (« on se voit » ne devient pas « on se verra »)' {
        Mock Appeler-LanguageTool { if ($texte -match 'que on') { [pscustomobject]@{ matches = @([pscustomobject]@{ offset = $texte.IndexOf('que on'); length = 6; message = 'élision'; rule = [pscustomobject]@{ category = [pscustomobject]@{ id = 'TYPOS' } }; replacements = @([pscustomobject]@{ value = 'qu''on' }) }) } } else { [pscustomobject]@{ matches = @() } } }
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = 'Je te confirme qu''on se verra samedi.' } } }
        (Corriger-Texte-Rapide 'je te confirme que on se voit samedi.').texte | Should Be 'Je te confirme qu''on se voit samedi.'
    }
    It 'le modèle réécrit trop : les propositions de LanguageTool sont appliquées telles quelles' {
        Mock Appeler-LanguageTool { [pscustomobject]@{ matches = @([pscustomobject]@{ offset = 3; length = 6; message = 'faute'; rule = [pscustomobject]@{ category = [pscustomobject]@{ id = 'TYPOS' } }; replacements = @([pscustomobject]@{ value = 'faisait' }) }) } }
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = 'Quelle journée magnifique et ensoleillée nous avons eue aujourd''hui au bord de la mer, vraiment.' } } }
        $r = Corriger-Texte-Rapide 'il fesait beau'
        $r.texte | Should Be 'il faisait beau'
        $r.source | Should Match 'LanguageTool'   # (09/12 : la proposition remplace déjà le mot signalé réécrit, avant le contrôle de longueur)
    }
    It 'sans Internet : le 8B corrige seul, et la réponse le dit' {
        Mock Appeler-LanguageTool { throw 'pas de réseau' }
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = 'il faisait beau' } } }
        $r = Corriger-Texte-Rapide 'il fesait beau'
        $r.texte | Should Be 'il faisait beau'
        $r.source | Should Match 'injoignable'
    }
}
Describe 'Internet : avec des faits en main, une page sans rien de neuf ne fait pas monter au 14B (02/12, cadenas 346 s)' {
    Mock Modeles-Installes { @($modele8b, 'qwen3:14b') }
    Mock Wikipedia-HorsLigne { '' }
    Mock Chercher-Web { if ($requete -match 'deviner') { "[1] Énigmes cadenas`n    https://enigmes.example/e`n    résumé" } else { "[1] Page cadenas`n    https://a.example/p1`n    résumé" } }
    Mock Passages-Utiles { "Texte de la page $url sur les cadenas " + ('x' * 300) }
    Mock Envoyer {
        $script:modelesVus += $corps.model
        $u = [string]$corps.messages[-1].content
        $j = if ($corps.format.required -contains 'indices') { '{"requete":"cadenas code oublié","indices":[]}' }
             elseif ($u -match 'Passages de la page https://a\.example') { '{"faits":"La molette mal placée appuie sur l''anse","complet":false,"requete":"cadenas deviner combinaison"}' }
             else { '{"faits":"La molette mal placée appuie sur l''anse","complet":false,"requete":""}' }
        [pscustomobject]@{ message = [pscustomobject]@{ content = $j }; done_reason = 'stop' }
    }
    It 'la page d''énigmes ne donne rien de neuf : la recherche s''arrête avec les faits, sans 8B ni 14B' {
        $script:modelesVus = @()
        $r = Rechercher-Internet 'comment ouvrir un cadenas à code quand on a oublié la combinaison' 6>$null
        $r | Should Match 'appuie sur l.anse'
        @($script:modelesVus | Where-Object { $_ -ne $modeleRapide }).Count | Should Be 0
    }
}
Describe 'Internet : des faits partiels sans piste -> faits gardés, résultat suivant, même modèle (02/12, vitesse : 120 s -> 32 s)' {
    Mock Modeles-Installes { @($modele8b, 'qwen3:14b') }
    Mock Wikipedia-HorsLigne { '' }
    Mock Chercher-Web { "[1] Page avec un début`n    https://a.example/p1`n    résumé`n[2] Page avec la méthode`n    https://b.example/p2`n    résumé" }
    Mock Passages-Utiles { "Texte de la page $url " + ('x' * 300) }
    Mock Envoyer {
        $script:modelesVus += $corps.model
        $u = [string]$corps.messages[-1].content
        $j = if ($corps.format.required -contains 'indices') { '{"requete":"cadenas molettes code oublié","indices":["anse"]}' }
             elseif ($u -match 'Passages de la page https://a\.example') { '{"faits":"Un cadenas à molettes a 3 ou 4 molettes","complet":false,"requete":""}' }
             else { '{"faits":"Tire sur l''anse ; tourne la 1re molette jusqu''au jeu","complet":true,"requete":""}' }
        [pscustomobject]@{ message = [pscustomobject]@{ content = $j }; done_reason = 'stop' }
    }
    It 'les faits de la 1re page restent, la 2e page est lue par le 4B, aucune escalade ni recherche de plus' {
        $script:modelesVus = @()
        $r = Rechercher-Internet 'comment ouvrir un cadenas à molettes si j''ai oublié le code' 6>$null
        $r | Should Match '3 ou 4 molettes'
        $r | Should Match 'Tire sur l.anse'
        @($script:modelesVus | Where-Object { $_ -ne $modeleRapide }).Count | Should Be 0
        Assert-MockCalled Chercher-Web -Times 1 -Exactly
    }
}

# 08/12/2026 (« tu peut faire l'etape 5 ») : après une boucle, le bilan ne voyait que la dernière session (deux consultations du carnet),
# les présentait comme des commandes lancées, et recopiait les exemples de sa propre consigne (« je relis localiser.ps1 »).
Describe 'Bilan-Partiel : toute la demande, et une aide consultée n''est pas une action' {
    It 'reçoit les commandes des sessions d''avant, sans les exemples du carnet, sans phrase à recopier' {
        $avant = $script:parcours
        $script:parcours = @{ etapes = @(
            @{ quoi = 'goose'; commandes = @('shell|winget list|GXT 177 Gaming Mouse') },
            @{ quoi = 'goose'; commandes = @('pc__carnet_commandes|{"quoi":"x"}|adb uninstall com.example.app') }) }
        $script:vu = ''
        Mock Repondre { $script:vu = ($Messages | ForEach-Object { $_.content }) -join "`n"; 'ok' }
        try { Bilan-Partiel 'fais l''étape 5' @('Commande : {"quoi":"x"}') | Out-Null } finally { $script:parcours = $avant }
        $script:vu | Should Match 'GXT 177 Gaming Mouse'
        $script:vu | Should Match 'Aide consultée \(rien n''a été exécuté'
        $script:vu | Should Not Match 'adb uninstall|localiser\.ps1|je lis le fichier'
    }
    It 'la description du carnet des commandes ne contient aucun exemple d''action à recopier' {
        $d = [IO.File]::ReadAllText((Join-Path $PSScriptRoot '..\outils\mcp-pc.ps1'), [Text.Encoding]::UTF8)
        $d | Should Not Match 'désinstaller application téléphone'
    }
}
