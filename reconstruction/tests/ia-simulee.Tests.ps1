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
        $r.ok | Should Be $true; $r.reponse | Should Be '(simulation)'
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