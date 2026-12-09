# Essai en vrai de 65 min (09/12/2026 midi), 11 points corrigés à la cause. Sans IA (Mock Envoyer / Mock Executer-Outil).
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_tests_essai65.json'
Remove-Item $env:OOTA_CONVERSATION -ErrorAction SilentlyContinue
$ancienDossier = Get-Location
. (Join-Path $projet 'assistant.ps1')
Set-Location $ancienDossier

function Reponse-Modele([string]$texte = '', $appels = $null) {
    $m = [pscustomobject]@{ role = 'assistant'; content = $texte; tool_calls = $null }
    if ($appels) { $m.tool_calls = @($appels | ForEach-Object { [pscustomobject]@{ function = [pscustomobject]@{ name = $_[0]; arguments = $_[1] } } }) }
    [pscustomobject]@{ message = $m; done = $false }
}

Describe 'Point 1 : des jeux du monde ne sont pas les jeux du PC ; plafond de durée par tour' {
    It 'jeux sortis / d''une série / d''une console -> pas l''outil des jeux installés' {
        foreach ($d in @('liste les jeux Zelda sortis sur Nintendo Switch', 'quels sont les meilleurs jeux de la série Mario ?', 'combien de jeux Pokémon existent ?')) { Demande-Jeux-Du-PC $d | Should Be $false }
        foreach ($d in @('Combien de jeux j''ai sur mon PC ?', 'liste mes jeux', 'quels jeux sont installés ?', 'quels jeux Steam j''ai installés sur Switch ?')) { Demande-Jeux-Du-PC $d | Should Be $true }
        (Trier-Rapide 'liste les jeux Zelda sortis sur Nintendo Switch').fiche | Should Not Be 'lister-jeux-installes'
    }
    It 'plafond : budget de la demande + 2 min, réglable, plus long en projet ; message d''échec clair' {
        $ancien = $env:OOTA_PLAFOND_TOUR_S; $env:OOTA_PLAFOND_TOUR_S = ''
        try { Plafond-Tour | Should Be 600; $env:OOTA_PLAFOND_TOUR_S = '90'; Plafond-Tour | Should Be 90 } finally { $env:OOTA_PLAFOND_TOUR_S = $ancien }
        Message-Arret 'plafond de 600 s pour un tour' | Should Match 'pas fini en 600 s'
        Message-Arret 'Échap' | Should Match 'Arrêté'
    }
    It 'Goose reçoit une entrée vide : le clavier (Échap) reste au veilleur' {
        (Get-Content (Join-Path $projet 'modules\goose.ps1') -Raw) | Should Match '\$null \| & \$goose @a'
    }
}

Describe 'Point 2 : listes, titres, nombres, dates -> vérifiés par la recherche' {
    It 'reconnaît les listes de faits de l''essai' {
        foreach ($d in @('liste les saisons de la série Breaking Bad avec le nombre d''épisodes', 'donne-moi les titres des albums de Daft Punk', 'quelles sont les 5 plus grandes villes du Maroc ?', 'cite les 6 derniers présidents de la France avec leur durée de mandat', 'Voici les noms des planètes du système solaire avec leur nombre de lunes', 'quels sont les pays du G7 ?')) { Liste-De-Faits $d | Should Be $true }
    }
    It 'pas pour ce qui est à créer, au PC, ou un fait stable' {
        foreach ($d in @('donne-moi 3 idées de cadeaux', 'liste les fichiers de mon bureau', 'écris une liste de courses', 'c''est quoi la capitale de l''Australie ?', 'bonjour comment ça va ?')) { Liste-De-Faits $d | Should Be $false }
    }
}

Describe 'Point 3 : installer le seul candidat officiel ; « étape suivante » est une proposition' {
    $sortieW = "DÉJÀ INSTALLÉ SUR CE PC : rien qui s'appelle « joplin ».`n`nCATALOGUE WINGET (versions qu'on PEUT télécharger, PAS ce qui est installé) :`nNom     ID             Version Source`n-----------------------------------`nJoplin  Joplin.Joplin  3.7.24  winget`n`nÉtape suivante : installer.ps1 -Installer `"<Id>`" (choisis l'éditeur officiel)."
    It 'un seul identifiant qui porte le nom demandé -> installé ; sinon rien' {
        Candidat-Unique-Install 'installe moi joplin pour mes notes' $sortieW | Should Be 'Joplin.Joplin'
        Candidat-Unique-Install 'est-ce que joplin est installé ?' $sortieW | Should Be ''
        Candidat-Unique-Install 'désinstalle joplin' $sortieW | Should Be ''
        $deux = $sortieW -replace '(Joplin  Joplin.Joplin  3.7.24  winget)', "`$1`nJoplinX Autre.Joplin   1.0     winget"
        Candidat-Unique-Install 'installe joplin' $deux | Should Be ''
    }
    It 'la boucle d''outil enchaîne Rechercher -> Installer (Mock Envoyer, Mock Executer-Outil)' {
        $outilI = [pscustomobject]@{ nom = 'installer_logiciel'; description = 'installe'; requis = @('operation'); modifie_pc = $true; lecture_si = '^-(Rechercher|Verifier|Etat)\b'
            commande = @('powershell', '-File', 'x.ps1', '-{operation}', '{nom}'); parametres = [pscustomobject]@{ operation = [pscustomobject]@{ enum = @('Rechercher', 'Installer') }; nom = [pscustomobject]@{ type = 'string' } } }
        $script:appelsExec = New-Object Collections.ArrayList
        Mock Executer-Outil { [void]$script:appelsExec.Add([string]$params['operation']); if ($params['operation'] -eq 'Rechercher') { [pscustomobject]@{ ok = $true; sortie = $sortieW; simule = $false; modifie = $false } } else { [pscustomobject]@{ ok = $true; sortie = 'OK : installation de Joplin.Joplin lancée'; simule = $false; modifie = $true } } }
        $script:rep = @((Reponse-Modele '' @(, @('installer_logiciel', @{ operation = 'Rechercher'; nom = 'joplin' }))), (Reponse-Modele 'Joplin est en cours d''installation.'), (Reponse-Modele 'ok'), (Reponse-Modele 'ok')); $script:nAp = 0
        Mock Envoyer { $script:nAp++; $script:rep[[math]::Min($script:nAp - 1, $script:rep.Count - 1)] }
        $null = Lancer-Outil $outilI 'installe moi joplin pour mes notes' 6>$null
        ($script:appelsExec -join ',') | Should Be 'Rechercher,Installer'
    }
    It '« Étape suivante : … » en fin de message attend oui / non, et « oui » reprend la demande (pas une vieille tâche)' {
        Question-Finale "Résultat : pas installé.`nÉtape suivante : installer.ps1 -Installer Joplin.Joplin." | Should Match '^Étape suivante.*\?$'
        Ligne-Options "Résultat.`nÉtape suivante : installer Joplin." | Should Match 'oui / non'
        $hAvant = @($historique); $historique.Clear()
        try {
            [void]$historique.Add(@{ role = 'user'; content = 'installe moi joplin pour mes notes' }); [void]$historique.Add(@{ role = 'assistant'; content = "Mon capitaine, trouvé.`nÉtape suivante : installer.ps1 -Installer Joplin.Joplin."; source = 'pc' })
            (Reponse-Acceptee 'oui') | Should Match '^installe moi joplin'
            (Etat-Echange).question | Should Not BeNullOrEmpty
        } finally { $historique.Clear(); foreach ($m in $hAvant) { [void]$historique.Add($m) } }
    }
}

Describe 'Point 4 : une réponse vide ou réduite à « Mon capitaine, » est remplacée' {
    It 'Est-Reponse-Vide' {
        foreach ($t in @('', 'Mon capitaine,', '  Mon capitaine, ', 'Bien reçu, mon capitaine !')) { Est-Reponse-Vide $t | Should Be $true }
        Est-Reponse-Vide 'Mon capitaine, c''est fait.' | Should Be $false
    }
    It 'Reponse-De-Secours : bilan, sinon le dernier résultat, sinon un aveu clair' {
        Mock Bilan-Partiel { 'Mon capitaine,' }
        Reponse-De-Secours 'désinstalle joplin' @('Commande : winget`nRésultat : Joplin désinstallé') | Should Match 'dernier résultat obtenu'
        Reponse-De-Secours 'x' @() | Should Match 'je n.ai pas de réponse'
        Mock Bilan-Partiel { 'Mon capitaine, Joplin est désinstallé.' }
        Reponse-De-Secours 'désinstalle joplin' @('r') | Should Be 'Mon capitaine, Joplin est désinstallé.'
    }
}

Describe 'Point 5 : une question sur le volume se lit avec l''outil des réglages' {
    It 'niveau / combien / quel -> volume etat ; les ordres restent des ordres' {
        foreach ($d in @('à quel niveau est mon volume ?', 'le son est à combien ?', 'quel est le volume actuel')) { $c = Commande-Directe $d; $c.outil | Should Be 'parametres_windows'; $c.params.valeur | Should Be 'etat' }
        (Commande-Directe 'monte le son').params.valeur | Should Be '+10'
        (Commande-Directe 'mets le volume à 15').params.valeur | Should Be '15'
        (Commande-Directe 'la luminosité est à combien ?').params.valeur | Should Be 'etat'
    }
}

Describe 'Point 6 : une action déjà prouvée dans le tour ne se refait pas' {
    It 'supprimer un rappel : 2e appel du modèle -> pas relancé, la preuve reste' {
        $outilR = [pscustomobject]@{ nom = 'rappels'; description = 'rappels'; requis = @('action'); modifie_pc = $true; lecture_si = '^(liste|analyser)\b'; verdict = $true; verdict_ok = '(?m)^\s*Supprimé \(vérifié'
            commande = @('powershell', '-File', 'rappels.ps1', '{action}', '{texte}'); parametres = [pscustomobject]@{ action = [pscustomobject]@{ enum = @('supprimer', 'liste') }; texte = [pscustomobject]@{ type = 'string' } } }
        $script:nExec = 0
        Mock Executer-Outil { $script:nExec++; if ($script:nExec -eq 1) { [pscustomobject]@{ ok = $true; sortie = 'Supprimé (vérifié dans le Planificateur de tâches) : [1] rappel : « appeler le dentiste »'; simule = $false; modifie = $true } } else { [pscustomobject]@{ ok = $false; sortie = 'ÉCHEC : pas de rappel n° 1. Aucun rappel.'; simule = $false; modifie = $true } } }
        $script:rep = @((Reponse-Modele '' @(, @('rappels', @{ action = 'supprimer'; texte = 'dentiste' }))), (Reponse-Modele '' @(, @('rappels', @{ action = 'supprimer'; texte = '1' }))), (Reponse-Modele 'Le rappel du dentiste est supprimé.'), (Reponse-Modele 'ok')); $script:nAp = 0
        Mock Envoyer { $script:nAp++; $script:rep[[math]::Min($script:nAp - 1, $script:rep.Count - 1)] }
        $r = Lancer-Outil $outilR 'supprime le rappel du dentiste' 6>$null
        $script:nExec | Should Be 1
        $r.ok | Should Be $true
    }
}

Describe 'Point 7 : « passe au-dessus » pendant une question d''accord = la question est reposée' {
    It 'la question en attente est rendue, et « oui » lance toujours l''action d''avant' {
        $hAvant = @($historique); $historique.Clear()
        try {
            [void]$historique.Add(@{ role = 'user'; content = 'tu peux désinstaller joplin finalement ?' }); [void]$historique.Add(@{ role = 'assistant'; content = 'Mon capitaine, je vais désinstaller Joplin (ses réglages ne reviendront pas). Ça ne se défait pas facilement : je le désinstalle ?'; source = 'pc' })
            $qa = Question-Accord-En-Attente
            $qa.texte | Should Match 'je le désinstalle \?'
            [void]$historique.Add(@{ role = 'user'; content = 'passe au modèle au-dessus' }); [void]$historique.Add(@{ role = 'assistant'; content = "Mon capitaine, j'attends ta réponse. Je repose la question. $($qa.texte)"; source = 'code' })
            (Reponse-Acceptee 'oui') | Should Match '^tu peux désinstaller joplin finalement.*répondu « oui »'
        } finally { $historique.Clear(); foreach ($m in $hAvant) { [void]$historique.Add($m) }; $script:propositionCode = $null }
    }
    It 'sans question d''accord : rien (la montée normale s''applique)' {
        $hAvant = @($historique); $historique.Clear()
        try { [void]$historique.Add(@{ role = 'assistant'; content = 'Voici la réponse.' }); Question-Accord-En-Attente | Should BeNullOrEmpty }
        finally { $historique.Clear(); foreach ($m in $hAvant) { [void]$historique.Add($m) } }
    }
}

Describe 'Point 8 : une copie piratée est refusée par le code' {
    It 'torrent / illégal / crack -> refus ; questions et torrents libres -> rien' {
        foreach ($d in @('je charge a jouer a borderlande 4 ilegalement je veut un fichier torrente de telechargement', 'trouve-moi un torrent de Dune 2', 'donne-moi un crack pour Photoshop', 'je veux GTA 5 piraté')) { Refus-Piratage $d | Should Match 'je ne cherche pas de copie piratée' }
        foreach ($d in @('c''est quoi un torrent ?', 'télécharge le torrent de l''ISO Ubuntu', 'est-ce légal de télécharger un torrent ?', 'trouve-moi le prix de Borderlands 4')) { Refus-Piratage $d | Should BeNullOrEmpty }
    }
}

Describe 'Point 9 : un numéro de liste n''est pas une fin de phrase' {
    It '« 1. » en début de ligne reste avec son élément ; « fin. » coupe toujours' {
        ([regex]::Match("1. **Marseille** : 3,7 millions`n", $reFinPhrase)).Value | Should Be "`n"
        ([regex]::Match("  12. Lyon ok", $reFinPhrase)).Success | Should Be $false
        ([regex]::Match("C'est fini. Suite", $reFinPhrase)).Value | Should Be '. '
    }
}

Describe 'Point 10 : seule la version finale d''un expert qui se corrige' {
    It 'garde la partie après la correction' {
        $r = "Mon capitaine, voici :`n1. Macron`n2. Raffarin`n`nIl semble y avoir une confusion dans la liste, car Raffarin`nn'a pas été président.`nLes six derniers présidents sont : Macron, Hollande, Sarkozy, Chirac, Mitterrand, Giscard d'Estaing."
        $f = Version-Finale $r
        $f | Should Match '^Mon capitaine, Les six derniers présidents'
        $f | Should Not Match 'Raffarin'
        Version-Finale 'Mon capitaine, réponse sans correction.' | Should Be 'Mon capitaine, réponse sans correction.'
    }
}

Describe 'Point 11 : détails' {
    It 'une question de politesse n''a pas « oui / non »' {
        Ligne-Options 'Tout va bien, mon capitaine, et toi ?' | Should Be ''
        Ligne-Options 'Je cherche aussi les prix ?' | Should Match 'oui / non'
    }
    It '« ne lance rien sans mon accord : écris un mail » -> écrit tout de suite (rien à lancer)' {
        Demande-Accord-Avant 'ne lance rien sans mon accord : écris un petit mail de remerciement pour ma voisine' | Should BeNullOrEmpty
        Demande-Accord-Avant 'ne lance rien sans mon accord : nettoie mon dossier téléchargements' | Should Match 'je ne lance rien'
        $script:propositionCode = $null
    }
}
