# Corrections du 09/12/2026 au soir (restes de A_AMELIORER.md). Sans IA.
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_tests_essai3.json'
Remove-Item $env:OOTA_CONVERSATION -ErrorAction SilentlyContinue
$ancienDossier = Get-Location
. (Join-Path $projet 'assistant.ps1')
Set-Location $ancienDossier

Describe 'Date passée : une réponse qui mélange « prévue » et « déjà passée » est vue comme fausse' {
    It 'le mélange est repéré ; une phrase juste ou un vrai futur ne le sont pas' {
        Melange-Futur-Passe "Mon capitaine, la date de sortie de GTA 6 est fixée au 19 novembre 2026, date qui a déjà eu lieu. Il sortait pour PlayStation 5." | Should Be $true
        Melange-Futur-Passe "La sortie était prévue pour le 3 mars, une date déjà passée." | Should Be $true
        Melange-Futur-Passe "Il est sorti le 19 novembre 2026 sur PlayStation 5 et Xbox Series X/S." | Should Be $false
        Melange-Futur-Passe "La sortie est prévue pour le 26 mai 2027." | Should Be $false
    }
}

Describe 'Fait du monde : décidé par le code, sans aiguilleur IA (lunes de Mars : 88 s de tri)' {
    It 'liste de faits -> recherche ; fait stable -> réponse directe' {
        (Decision-Savoir-Par-Code 'combien de lunes a Mars ?').type | Should Be 'recent'
        (Decision-Savoir-Par-Code 'quels sont les pays du G7 ?').type | Should Be 'recent'
        (Decision-Savoir-Par-Code 'liste les saisons de Breaking Bad').type | Should Be 'recent'
        (Decision-Savoir-Par-Code "c'est quoi la capitale de l'Australie ?").type | Should Be 'simple'
    }
    It 'le PC, moi, un simple verbe « liste » ou une action restent à l''aiguilleur' {
        foreach ($d in @('liste les processus qui tournent', 'combien de fichiers dans mon bureau ?', 'liste les jeux installés', 'combien de place reste sur le disque ?', 'quel temps fait-il demain ?', 'ouvre le bloc-notes')) { Decision-Savoir-Par-Code $d | Should Be $null }
    }
    It 'le tri n''appelle pas l''aiguilleur IA pour « combien de lunes a Mars ? »' {
        Mock Classer { throw 'aiguilleur appelé' }
        Mock Envoyer { throw 'modèle appelé' }
        { $c = Decision-Savoir-Par-Code 'combien de lunes a Mars ?'; if (-not $c) { Classer 'x' } } | Should Not Throw
    }
}

Describe 'Correcteur : un mot signalé n''est pas réécrit en un autre mot' {
    It 'trop loin de l''original -> la proposition de LanguageTool la plus proche' {
        $spans = @([pscustomobject]@{ debut = 0; longueur = 11; propositions = @('Pouvez-vous') })
        Garder-Seulement-Fautes "Pouvez vous m'aider ?" "Pourriez-vous m'aider ?" $spans | Should Be "Pouvez-vous m'aider ?"
    }
    It 'une vraie correction proche (pluriel) est gardée, même hors des propositions' {
        $spans = @([pscustomobject]@{ debut = 4; longueur = 6; propositions = @("l'enfant") })
        Garder-Seulement-Fautes 'les enfant ont mangé' 'les enfants ont mangé' $spans | Should Be 'les enfants ont mangé'
    }
}

Describe 'Résumé de document : page sur la ligne du point, et qui fait l''action (A_AMELIORER du 02/12)' {
    It 'la consigne du résumé le dit (texte du modèle non testable sans IA)' {
        $src = Get-Content (Join-Path $projet 'assistant.ps1') -Raw -Encoding UTF8
        $src | Should Match 'jamais seule sur une ligne'
        $src | Should Match "garde qui fait l'action"
    }
}

Describe 'Texte libre passé à un autre powershell.exe : arrive intact (météo Tanger : « paramètre introuvable »)' {
    It 'guillemets, tirets en tête, barre oblique finale et texte vide passent sans casser les paramètres' {
        $echo = Join-Path $TestDrive 'echo.ps1'
        Set-Content $echo 'param([string]$Contexte = "absent", [string]$Ville = "") "[$Contexte]|[$Ville]"' -Encoding UTF8
        foreach ($t in @('voici l''erreur "--------------------------- Gxt177 ---" fin', '-abc', 'C:\dossier avec espace\', 'dit "oui"')) {
            $r = (& powershell -NoProfile -ExecutionPolicy Bypass -File $echo -Contexte (Arg-Texte $t) -Ville Tanger 2>&1 | Out-String).Trim()
            $r | Should Be "[$($t -replace '^-', ' -')]|[Tanger]"
        }
        (& powershell -NoProfile -ExecutionPolicy Bypass -File $echo -Contexte (Arg-Texte '') -Ville Tanger 2>&1 | Out-String).Trim() | Should Be '[ ]|[Tanger]'
    }
}

Describe 'Liste Wikipédia : lignes d''un paragraphe et critère de la question (Zelda sur Switch : « pas trouvé la liste »)' {
    $wp = Join-Path $projet 'outils\wikipedia.ps1'
    $html = @'
<div class="mw-heading"><h2>Jeux vidéo</h2></div>
<div class="mw-heading"><h3>Série principale</h3></div>
<table class="toccolours"><tr><td><p>1986 : NES (<i>The Legend of Zelda</i>)<br />1998 : Nintendo 64 (<i>Ocarina of Time</i>)<br />2017 : Wii U / Nintendo Switch (<i>Breath of the Wild</i>)<br />2023 : Nintendo Switch (<i>Tears of the Kingdom</i>)</p></td></tr></table>
<div class="mw-heading"><h2>Notes et références</h2></div><ol><li>réf 1</li><li>réf 2</li><li>réf 3</li></ol>
'@
    $f = Join-Path $TestDrive 'zelda.html'; [IO.File]::WriteAllText($f, $html, [Text.Encoding]::UTF8)
    It 'seules les lignes qui citent « Nintendo Switch » sont gardées' {
        $s = (& $wp -Quoi 'jeux Zelda Nintendo Switch' -Liste -Question 'liste les jeux Zelda sortis sur Nintendo Switch' -Html $f -Titre 'Liste de jeux et de produits dérivés de The Legend of Zelda') -join "`n"
        $s | Should Match '^LISTE : '
        $s | Should Match 'Breath of the Wild'
        $s | Should Match 'Tears of the Kingdom'
        $s | Should Not Match 'Ocarina'
    }
    It 'sans critère, toutes les lignes de la liste' {
        $s = (& $wp -Quoi 'jeux Zelda' -Liste -Question 'liste les jeux Zelda' -Html $f -Titre 'Liste de jeux et de produits dérivés de The Legend of Zelda') -join "`n"
        $s | Should Match 'Ocarina'
    }
}

Describe 'Liste Wikipédia : tableau avant le 1er titre, index alphabétique ignoré (villes du Maroc : « A à Z »)' {
    $wp = Join-Path $projet 'outils\wikipedia.ps1'
    It 'le tableau du début de page est lu' {
        $html = '<p>' + ('Intro ' * 50) + '</p><table class="wikitable"><tr><th>Numéro</th><th>Ville</th><th>Année</th></tr><tr><td>1</td><td>Marseille</td><td>2024</td></tr><tr><td>2</td><td>Fès</td><td>2024</td></tr><tr><td>3</td><td>Tanger</td><td>2024</td></tr><tr><td>4</td><td>Marrakech</td><td>2024</td></tr></table><div class="mw-heading"><h2>Notes et références</h2></div><ol><li>a</li><li>b</li><li>c</li></ol>'
        $f = Join-Path $TestDrive 'v.html'; [IO.File]::WriteAllText($f, $html, [Text.Encoding]::UTF8)
        $s = (& $wp -Quoi 'villes Maroc' -Liste -Question 'les 5 plus grandes villes du Maroc' -Html $f -Titre 'Liste des grandes villes du Maroc par population') -join "`n"
        $s | Should Match '^LISTE : '
        $s | Should Match '- Marseille'
        $s2 = (& $wp -Quoi 'villes Maroc' -Liste -Question 'les 2 plus grandes villes du Maroc' -Html $f -Titre 'Liste des grandes villes du Maroc par population') -join "`n"
        $s2 | Should Match '- Fès'
        $s2 | Should Not Match 'Tanger'
    }
    It 'des sous-titres A, B, C… ne sont pas une liste de villes' {
        $html = '<div class="mw-heading"><h2>Les villes de A à Z</h2></div>' + ((65..70 | ForEach-Object { '<div class="mw-heading"><h3>' + [char]$_ + '</h3></div><p>texte</p>' }) -join '')
        $f = Join-Path $TestDrive 'az.html'; [IO.File]::WriteAllText($f, $html, [Text.Encoding]::UTF8)
        ((& $wp -Quoi 'villes Maroc' -Liste -Question 'les 5 plus grandes villes du Maroc' -Html $f -Titre 'Liste des villes du Maroc') -join "`n") | Should Match '^AUCUNE LISTE'
    }
}

Describe 'Liste Wikipédia : « avec le nombre d''épisodes » et cases fusionnées (Breaking Bad : nombres inventés)' {
    $wp = Join-Path $projet 'outils\wikipedia.ps1'
    It 'chaque saison reçoit son nombre d''épisodes, même dans une case fusionnée ; « Bad » n''est pas un critère' {
        $html = '<div class="mw-heading"><h2>Panorama des saisons</h2></div><table class="wikitable"><tr><th rowspan="2">Saison</th><th rowspan="2">Nombre d''épisodes</th><th colspan="2">Diffusion</th></tr><tr><th>Début</th><th>Fin</th></tr><tr><td>1</td><td>7</td><td>janvier</td><td>mars</td></tr><tr><td>2</td><td rowspan="3">13</td><td>mars</td><td>mai</td></tr><tr><td>3</td><td>mars</td><td>juin</td></tr><tr><td>4</td><td>juillet</td><td>octobre</td></tr><tr><td>5</td><td>16</td><td>juillet</td><td>septembre</td></tr></table><div class="mw-heading"><h2>Saison 2</h2></div><table class="wikitable"><tr><th>N°</th><th>Titre</th></tr><tr><td>1</td><td>Seven Thirty-Seven</td></tr><tr><td>2</td><td>Grilled</td></tr><tr><td>3</td><td>Bit by a Dead Bee</td></tr><tr><td>7</td><td>Negro y Azul</td></tr><tr><td>8</td><td>Better Call Saul</td></tr><tr><td>9</td><td>Good Cop / Bad Cop</td></tr></table>'
        $f = Join-Path $TestDrive 'bb.html'; [IO.File]::WriteAllText($f, $html, [Text.Encoding]::UTF8)
        $s = (& $wp -Quoi 'saisons Breaking Bad' -Liste -Question "liste les saisons de Breaking Bad avec le nombre d'épisodes" -Html $f -Titre 'Liste des épisodes de Breaking Bad') -join "`n"
        $s | Should Match "- Saison 1 — Nombre d'épisodes : 7"
        $s | Should Match "- Saison 4 — Nombre d'épisodes : 13"
        $s | Should Not Match 'Good Cop'
    }
}

Describe 'Ligne d''options : une demande citée « … ? » ne cache pas la proposition d''oOTA' {
    It '« Je passe au 14B … pour « GTA 6 est sorti quand ? » ? » -> Réponds : oui / non' {
        Ligne-Options "Mon capitaine, je suis déjà sur le plus gros modèle libre que j'ai (8B). Je passe au 14B (qui n'est pas libre : il peut refuser) pour « GTA 6 est sorti quand ? » ?" | Should Match '^Réponds : oui / non'
        Ligne-Options "Mon capitaine, tout va bien, et toi, ça va ?" | Should Be ''
    }
}
