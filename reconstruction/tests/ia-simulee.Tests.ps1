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
        @($script:argsGoose[1]) -contains $modeleExpert | Should Be $true
        ($script:incidentsTache -join ' ') | Should Match 'tournait en rond'
        ($script:incidentsTache -join ' ') | Should Match 'git clone .* ratée'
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
    # 23/11/2026 (test en vrai, n°202) : « The model returned an empty response. Please resend your message » donné comme réponse
    It 'n°202 : réponse vide de Goose (message technique en anglais) -> jamais montrée telle quelle' {
        Jouer @(@((Ev-Commande 'Rename-Item "C:\x\note 1.txt" "2026 note 1.txt"' ''), (Ev-Texte 'The model returned an empty response. Please resend your message to continue.')), @((Ev-Texte 'The model returned an empty response. Please resend your message to continue.')))
        Lancer-Goose 'renomme les fichiers note' 6>$null
        ($historique | Select-Object -Last 1).content | Should Not Match 'empty response|resend'
    }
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
# « je le désinstalle ? » n'arrivait jamais à l'utilisateur, même dans la vraie fenêtre.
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