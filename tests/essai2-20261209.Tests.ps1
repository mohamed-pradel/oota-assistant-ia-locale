# 2e essai en vrai du 09/12/2026 (après-midi) : points 1 à 7 de A_AMELIORER.md. Sans IA (Mock Envoyer quand un modèle serait appelé).
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_tests_essai2.json'
Remove-Item $env:OOTA_CONVERSATION -ErrorAction SilentlyContinue
$ancienDossier = Get-Location
. (Join-Path $projet 'assistant.ps1')
Set-Location $ancienDossier

Describe 'Point 1 : créer / supprimer UN dossier = fait et vérifié par le code' {
    It 'la demande est comprise (nom, lieu, action) ; une 2e action reste à Goose' {
        $d = Demande-Dossier 'crée un dossier essai-oota sur mon bureau'
        $d.action | Should Be 'creer'; $d.nom | Should Be 'essai-oota'; $d.lieu | Should Be 'bureau'
        (Demande-Dossier 'Mon capitaine, supprime le dossier « Factures 2024 » dans Documents').action | Should Be 'supprimer'
        (Demande-Dossier 'Mon capitaine, supprime le dossier « Factures 2024 » dans Documents').nom | Should Be 'Factures 2024'
        (Demande-Dossier "fais un nouveau dossier qui s'appelle Photos vacances").nom | Should Be 'Photos vacances'
        Demande-Dossier "crée un dossier qui s'appelle essai sur mon bureau et mets dedans un fichier texte avec la date" | Should Be $null
        Demande-Dossier 'tu peux créer un dossier ?' | Should Be $null
        (Trier-Rapide 'efface le dossier brouillons du bureau').sujet | Should Be 'dossier'
    }
    It 'créer : le dossier est créé puis vérifié ; déjà là -> rien n''est changé' {
        Mock Dossier-Connu { $TestDrive }
        $r = Faire-Dossier 'crée un dossier essai-oota sur le bureau'
        $r | Should Match "c'est fait.*vérifié"
        Test-Path (Join-Path $TestDrive 'essai-oota') | Should Be $true
        Faire-Dossier 'crée un dossier essai-oota sur le bureau' | Should Match 'existe déjà'
    }
    It 'supprimer : l''accord d''abord (proposition gardée), « oui » la lance, introuvable = dit' {
        Mock Dossier-Connu { $TestDrive }
        New-Item -ItemType Directory -Force (Join-Path $TestDrive 'a-jeter') | Out-Null
        $script:propositionCode = $null
        $r = Faire-Dossier 'supprime le dossier a-jeter du bureau'
        $r | Should Match 'corbeille \?$'
        Test-Path (Join-Path $TestDrive 'a-jeter') | Should Be $true
        $script:propositionCode.demande | Should Match "^supprime le dossier « a-jeter »"
        (Demande-Dossier $script:propositionCode.demande).action | Should Be 'supprimer'   # la demande gardée est bien relue au « oui »
        $ancienS = $Simuler; $Simuler = $true
        try { Faire-Dossier $script:propositionCode.demande | Should Match '^\(simulation\).*corbeille' } finally { $Simuler = $ancienS; $script:propositionCode = $null }
        Faire-Dossier 'supprime le dossier inexistant-xyz' | Should Match "je ne trouve pas.*Rien n'a été supprimé"
    }
    It 'la « méthode qui a déjà marché » ne sert que pour la même action (pas une tâche plus grosse, pas l''inverse)' {
        $ancien = $fichierRecettes; $script:fichierRecettes = Join-Path $TestDrive 'recettes.json'
        try {
            Noter-Recette "crée un dossier qui s'appelle essai-oota sur mon bureau et mets dedans un fichier texte avec la date d'aujourd'hui" @('shell|New-Item -ItemType Directory x|ok', 'shell|Set-Content x\date.txt|ok') 'Fait.'
            Trouver-Recette 'crée un dossier essai-oota sur mon bureau' | Should BeNullOrEmpty
            Noter-Recette 'crée le dossier essai-oota sur le bureau' @('shell|New-Item -ItemType Directory x|ok') 'Fait.'
            Trouver-Recette 'supprime le dossier essai-oota sur le bureau' | Should BeNullOrEmpty
            (Trouver-Recette 'crée un dossier essai-oota sur le bureau').demande | Should Match '^crée le dossier'
        } finally { $script:fichierRecettes = $ancien }
    }
}

Describe 'Point 2 : météo, villes homonymes' {
    $j = '{"results":[{"name":"Tangerang","admin1":"Banten","country":"Indonésie","country_code":"ID","population":1798601},{"name":"Tanger","admin1":"Tanger-Tétouan-Al Hoceïma","country":"Maroc","country_code":"MA","population":947952},{"name":"Tanger","admin1":"Virginie","country":"États-Unis","country_code":"US","population":0}]}'
    $meteo = Join-Path $projet 'outils\meteo.ps1'
    It 'le nom exact passe devant un nom plus peuplé qui commence pareil ; pays affiché ; homonyme signalé' {
        $s = (& $meteo -Ville 'Tanger' -Resultats $j) -join "`n"
        $s | Should Match '(?m)^LIEU : Tanger$'
        $s | Should Match 'REGION : .*Maroc'
        $s | Should Match 'HOMONYMES : Tangerang \(Banten, Indonésie\)'
    }
    It 'un pays cité dans la conversation départage deux villes au même nom' {
        $j2 = '{"results":[{"name":"Valence","admin1":"Communauté valencienne","country":"Espagne","country_code":"ES","population":800000},{"name":"Valence","admin1":"Auvergne-Rhône-Alpes","country":"France","country_code":"FR","population":64000}]}'
        ((& $meteo -Ville 'Valence' -Resultats $j2 -Contexte 'je pars en vacances en Espagne') -join "`n") | Should Match 'REGION : .*Espagne'
    }
}

Describe 'Point 3 : une liste de faits vient de la page Wikipédia complète, extraite par le code' {
    $wp = Join-Path $projet 'outils\wikipedia.ps1'
    $html = @'
<div class="mw-heading"><h2 id="Synopsis">Synopsis</h2></div><p>La saga.</p>
<div class="mw-heading"><h3>Harry Potter à l'école des sorciers</h3></div><p>…</p>
<div class="mw-heading"><h3>Harry Potter et la Chambre des secrets</h3></div><p>…</p>
<div class="mw-heading"><h3>Harry Potter et le Prisonnier d'Azkaban</h3></div><p>…</p>
<div class="mw-heading"><h2>Accueil critique</h2></div>
<table class="wikitable"><tr><th>Film</th><th>Rotten Tomatoes</th></tr>
<tr><td>Harry Potter à l'école des sorciers</td><td>80 %</td></tr><tr><td>Harry Potter et la Chambre des secrets</td><td>82 %</td></tr>
<tr><td>Harry Potter et le Prisonnier d'Azkaban</td><td>90 %</td></tr><tr><td>Harry Potter et la Coupe de feu</td><td>88 %</td></tr>
<tr><td>Harry Potter et l'Ordre du Phénix</td><td>78 %</td></tr></table>
<div class="mw-heading"><h2>Notes et références</h2></div><ol><li>réf 1</li><li>réf 2</li><li>réf 3</li></ol>
'@
    $f = Join-Path $TestDrive 'hp.html'; [IO.File]::WriteAllText($f, $html, [Text.Encoding]::UTF8)
    It 'le tableau dont l''en-tête nomme ce qu''on cherche donne la liste complète' {
        $s = (& $wp -Quoi 'Harry Potter films' -Liste -Question 'liste les films Harry Potter' -Html $f -Titre 'Harry Potter (série de films)') -join "`n"
        $s | Should Match '^LISTE : '
        $s | Should Match "- Harry Potter et l'Ordre du Phénix"
        $s | Should Not Match 'réf 1'
    }
    It 'une page d''un autre sujet ne donne pas de liste (mieux vaut rien qu''une liste fausse)' {
        ((& $wp -Quoi 'jeux Zelda' -Liste -Question 'liste les jeux Zelda sortis sur Switch' -Html $f -Titre 'Nintendo Switch') -join "`n") | Should Match '^AUCUNE LISTE'
    }
    It 'Rechercher-Internet : une liste trouvée par le code est donnée telle quelle, sans lire de pages ni résumer' {
        Mock Modeles-Installes { @() }
        Mock Envoyer { [pscustomobject]@{ message = [pscustomobject]@{ content = '{"requete":"Harry Potter films","indices":[]}' } } }
        Mock Liste-Wikipedia { "LISTE : Films (3 éléments, page Wikipédia « Harry Potter », https://fr.wikipedia.org/wiki/Harry_Potter)`n- A`n- B`n- C" }
        Mock Chercher-Web { throw 'ne devrait pas chercher' }
        $r = Rechercher-Internet 'liste les films Harry Potter'
        $r | Should Match 'liste complète lue par oOTA sur Wikipédia'
        $r | Should Match '- C'
    }
}

Describe 'Point 4 : une réponse JSON coupée ne lève plus d''exception (ni ligne d''erreur dans le journal)' {
    It 'Lire-Faits-Json répare sans passer par une exception' {
        $Error.Clear()
        $v = Lire-Faits-Json "{`n  `"complet`": false,`n  `"faits`": `"Memento, Inception, Interstellar, Dunkerque, Oppenheimer, L'Odyss" $true
        $v.faits | Should Match '^Memento, Inception'
        $Error.Count | Should Be 0
    }
}

Describe 'Point 6 : « écris dedans » vise la fenêtre ouverte ; « oui » sans proposition ne reprend pas une tâche' {
    It '« écris dedans : … » juste après une fenêtre ouverte -> outil d''écriture ; sans fenêtre récente -> rien de spécial' {
        $ancien = $env:OOTA_FENETRE_ETAT; $env:OOTA_FENETRE_ETAT = Join-Path $TestDrive 'fenetre.json'
        try {
            [IO.File]::WriteAllText($env:OOTA_FENETRE_ETAT, (@{ handle = 123; titre = 'Sans titre - Bloc-notes'; date = (Get-Date).ToString('o') } | ConvertTo-Json))
            Texte-Pour-Fenetre 'écris dedans : bonjour test' | Should Be 'bonjour test'
            Texte-Pour-Fenetre 'tape dans la fenêtre « salut »' | Should Be 'salut'
            (Trier-Rapide 'écris dedans : bonjour test').sujet | Should Be 'ecrire-fenetre'
            [IO.File]::WriteAllText($env:OOTA_FENETRE_ETAT, (@{ handle = 123; titre = 'x'; date = (Get-Date).AddHours(-3).ToString('o') } | ConvertTo-Json))
            Texte-Pour-Fenetre 'écris dedans : bonjour test' | Should Be ''
        } finally { $env:OOTA_FENETRE_ETAT = $ancien }
    }
    It 'un « oui » seul, sans question d''oOTA, ne reprend pas la tâche de Goose (« continue » oui)' {
        $hAvant = @($historique); $historique.Clear(); $tAvant = $script:tache; $aAvant = $script:accordAttendu
        try {
            $script:accordAttendu = $false
            $script:tache = [ordered]@{ objectif = 'écris dedans : bonjour test'; fiche = 'aucune'; debut = (Get-Date).ToString('o'); maj = (Get-Date).ToString('o'); fini = $false; indexHisto = 0; derniere = '' }
            [void]$historique.Add(@{ role = 'user'; content = 'écris dedans : bonjour test' }); [void]$historique.Add(@{ role = 'assistant'; content = "J'ai créé le fichier bonjour_test.txt sur le Bureau."; source = 'pc' })
            Suite-De-Tache 'oui' | Should Be $null
            Suite-De-Tache 'continue' | Should Be 'continuer'
        } finally { $historique.Clear(); foreach ($m in $hAvant) { [void]$historique.Add($m) }; $script:tache = $tAvant; $script:accordAttendu = $aAvant }
    }
}

Describe 'Point 7 : accroche « Mon capitaine »' {
    It 'le nom d''oOTA et un surnom déformé en tête de réponse partent ; une traduction a l''accroche sur sa propre ligne' {
        $sAvant = $script:surnom; $dAvant = $script:demandeDuTour; $script:surnom = 'mon capitaine'
        try {
            $script:demandeDuTour = 'Canada ?'
            Ajouter-Capitaine 'OOTA, le capitaine, Ottawa.' | Should Be 'Mon capitaine, Ottawa.'
            $script:demandeDuTour = 'traduis en anglais : je voudrais un café'
            Ajouter-Capitaine 'Mon capitaine, I would like a coffee.' | Should Be "Mon capitaine, voici la traduction :`n`nI would like a coffee."
            $script:demandeDuTour = 'quelle heure est-il ?'
            Ajouter-Capitaine 'Mon capitaine, il est midi.' | Should Be 'Mon capitaine, il est midi.'
        } finally { $script:surnom = $sAvant; $script:demandeDuTour = $dAvant }
    }
}
