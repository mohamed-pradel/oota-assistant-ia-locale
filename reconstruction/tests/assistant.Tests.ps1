# Tests unitaires d'assistant.ps1 (Pester 3.4, fourni avec Windows) : SANS IA, en quelques secondes.
# Les réponses des modèles sont imposées (Mock Envoyer) : on teste le code d'oOTA autour, pas le modèle.
# Lancer : tests\lancer-tests.ps1   (ou : Invoke-Pester tests\assistant.Tests.ps1)
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_tests_unitaires.json'
Remove-Item $env:OOTA_CONVERSATION -ErrorAction SilentlyContinue
$ancienDossier = Get-Location
. (Join-Path $projet 'assistant.ps1')
Set-Location $ancienDossier

function Nouvel-Historique([object[]]$messages) {
    $h = New-Object System.Collections.ArrayList
    foreach ($m in $messages) { [void]$h.Add(@{ role = $m[0]; content = $m[1] }) }
    return , $h
}

Describe 'Tri sans IA (Trier-Rapide) : les 82 questions du banc décidées par des règles' {
    $cas = [IO.File]::ReadAllText((Join-Path $ici 'tri-sans-ia.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json
    foreach ($t in $cas) {
        It "« $($t.q) » -> $($t.type) $($t.fiche) $($t.sujet)" {
            $r = Trier-Rapide $t.q
            $r | Should Not BeNullOrEmpty
            $r.type | Should Be $t.type
            if ($t.fiche) { $r.fiche | Should Be $t.fiche }
            if ($t.sujet) { $r.sujet | Should Be $t.sujet }
        }
    }
}

Describe 'Petites fonctions' {
    It 'Sans-Accents retire les accents ET met en minuscules (la vérification d''installer_logiciel en dépend)' { Sans-Accents 'Téléchargements à VLC' | Should BeExactly 'telechargements a vlc' }
    It 'une seule fonction Sans-Accents (16/11 : un doublon remplaçait l''originale)' {
        $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $projet 'assistant.ps1'), [ref]$null, [ref]$null)
        $noms = @($ast.FindAll({ $args[0] -is [Management.Automation.Language.FunctionDefinitionAst] }, $false) | ForEach-Object Name)
        @($noms | Group-Object | Where-Object Count -gt 1 | ForEach-Object Name) | Should BeNullOrEmpty
    }
    It 'Mots-Sujet garde les mots de sujet, sans les mots vides ni le pluriel' {
        $m = Mots-Sujet 'quels sont les plus gros fichiers dans mes téléchargements'
        $m -contains 'fichier' | Should Be $true
        $m -contains 'dans' | Should Be $false
    }
    It 'Partie-Demande : dans un long texte collé, seulement la demande' {
        $q = 'Résume ce texte en 5 points : ' + ('blabla 22 h 00 ' * 60)
        Partie-Demande $q | Should Be 'Résume ce texte en 5 points'
    }
    It 'Nom-oOTA écrit toujours « oOTA »' { Nom-oOTA 'je parle de toi oota' | Should Match 'oOTA' }
}

Describe 'Lecture du clavier (Lire-Suite) : Effacer marche, même par SSH (17/11)' {
    function Touche([char]$c, [int]$cle) { New-Object ConsoleKeyInfo $c, ([Enum]::ToObject([ConsoleKey], $cle)), $false, $false, $false }
    Mock Write-Host {}
    It 'Effacer (Backspace, caractère 8) retire aussi la 1re lettre déjà lue pour F2' {
        $script:touches = [Collections.Queue]@((Touche ([char]8) 8), (Touche 'o' 79), (Touche "`r" 13))
        Mock Lire-Touche { $script:touches.Dequeue() }
        Lire-Suite 'x' | Should BeExactly 'o'
    }
    It 'Effacer envoyé par SSH (caractère 127, DEL) efface aussi' {
        $script:touches = [Collections.Queue]@((Touche 'a' 65), (Touche 'b' 66), (Touche ([char]127) 0), (Touche "`r" 13))
        Mock Lire-Touche { $script:touches.Dequeue() }
        Lire-Suite '' | Should BeExactly 'a'
    }
    It 'Effacer sur une ligne vide ne plante pas' {
        $script:touches = [Collections.Queue]@((Touche ([char]127) 0), (Touche "`r" 13))
        Mock Lire-Touche { $script:touches.Dequeue() }
        Lire-Suite '' | Should BeExactly ''
    }
}

Describe 'Suites de conversation (règles)' {
    It '« et dans mes documents ? » est une suite' { 'et dans mes documents ?' -match $reSuite | Should Be $true }
    It '« ok vas-y lance le » est une suite' { 'ok vas-y lance le' -match $reSuite | Should Be $true }
    # (« quelle heure est-il ? » compte comme une suite à cause du « il » : sans danger, la réécriture recopie la question)
    It '« combien de jeux j''ai ? » n''est pas une suite' { "combien de jeux j'ai ?" -match $reSuite | Should Be $false }
    It '« tu as pu voir ? » est une relance' { 'tu as pu voir ?' -match $reRelance | Should Be $true }
}

Describe 'Question-Autonome (réponse du modèle imposée)' {
    It '16/11 : « et dans mes documents ? » reprend la demande d''avant avec le détail changé' {
        $historique = Nouvel-Historique @(@('user', "c'est quoi les 3 plus gros fichier dans mes telechargement ?"), @('assistant', 'Les 3 plus gros fichiers dans tes Téléchargements sont : …'))
        Mock Envoyer { [pscustomobject]@{ message = @{ content = "C'est quoi les 3 plus gros fichiers dans mes documents ?" } } }
        Question-Autonome 'et dans mes documents ?' | Should Be "C'est quoi les 3 plus gros fichiers dans mes documents ?"
    }
    It '16/11 : une réécriture qui invente un sujet (« le jeu du serpent ») est refusée' {
        $historique = Nouvel-Historique @(@('user', 'est ce que mon site oota-v2 marche en ce moment ?'), @('assistant', 'Ton site oota-v2 marche, code HTTP 200.'))
        Mock Envoyer { [pscustomobject]@{ message = @{ content = 'ok lance le jeu du serpent' } } }
        Question-Autonome 'ok vas-y lance le' | Should Be 'ok vas-y lance le'
    }
    It 'une réécriture qui reprend le sujet de la conversation est gardée' {
        $historique = Nouvel-Historique @(@('user', 'est ce que mon site oota-v2 marche en ce moment ?'), @('assistant', 'Ton site oota-v2 marche, code HTTP 200.'))
        Mock Envoyer { [pscustomobject]@{ message = @{ content = 'lance le site oota-v2' } } }
        Question-Autonome 'ok vas-y lance le' | Should Be 'lance le site oota-v2'
    }
    It 'sans conversation, la question reste telle quelle (pas d''appel au modèle)' {
        $historique = Nouvel-Historique @()
        Mock Envoyer { throw 'ne doit pas être appelé' }
        Question-Autonome 'et dans mes documents ?' | Should Be 'et dans mes documents ?'
    }
}

Describe 'Accord à une question d''oOTA (Reponse-Acceptee)' {
    It '« oui » après « je lance l''installation ? » devient la demande d''avant, à faire' {
        $historique = Nouvel-Historique @(@('user', 'tu serais capable d''installer VLC ?'), @('assistant', 'Oui, il faut winget, il est là. Je lance l''installation ?'))
        $r = Reponse-Acceptee 'oui'
        $r | Should Match 'installer VLC'
        $r | Should Match 'fais-le maintenant'
    }
    It '20/11 : « vasy explique moi » choisit dans la proposition d''oOTA (pas une explication du mot « vas-y »)' {
        $historique = Nouvel-Historique @(@('user', 'tu penses pouvoir refaire le jeu du serpent ?'), @('assistant', 'Bien sûr ! Tu veux que je commence par le code ou tu préfères que je t''explique comment ça fonctionne d''abord ?'))
        $r = Reponse-Acceptee 'vasy explique moi'
        $r | Should Match '^explique moi \('
        $r | Should Match 'refaire le jeu du serpent'
        Sans-Annexes $r | Should Be 'explique moi'
    }
    It '20/11 : « ok super » n''est pas un choix' {
        $historique = Nouvel-Historique @(@('user', 'x'), @('assistant', 'Tu veux la recette ?'))
        Reponse-Acceptee 'ok super' | Should BeNullOrEmpty
    }
    It '« oui » sans question d''oOTA juste avant : rien' {
        $historique = Nouvel-Historique @(@('user', 'salut'), @('assistant', 'Salut mon capitaine.'))
        Reponse-Acceptee 'oui' | Should BeNullOrEmpty
    }
}

Describe 'Décision importante demandée (Decision-Demandee)' {
    It 'une question sur une suppression remonte à l''utilisateur' { Decision-Demandee 'Je supprime le dossier data ? Confirme-moi.' | Should Be $true }
    It '15/11 : un constat avec « mot de passe » ne bloque pas la tâche' { Decision-Demandee "J'ai repéré que .env.local contient un mauvais mot de passe. Je le corrige et je lance la suite." | Should Be $false }
}

Describe 'Micro indisponible : oOTA dit pourquoi (17/11, F2 muet)' {
    It 'voix coupée par OOTA_SANS_VOIX : la raison est donnée, rien n''est lancé' {
        $ancien = $env:OOTA_SANS_VOIX; $ancienSsh = $env:SSH_CONNECTION
        # Demarrer-Oreille est après le « return » du chargement des fonctions : on la lit dans assistant.ps1 (AST)
        $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $projet 'assistant.ps1'), [ref]$null, [ref]$null)
        Invoke-Expression ($ast.Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Demarrer-Oreille' }, $true).Extent.Text)
        try {
            $env:OOTA_SANS_VOIX = '1'; $env:SSH_CONNECTION = $null; $script:oreille = $null; $script:raisonSansMicro = ''
            Demarrer-Oreille
            $script:oreille | Should BeNullOrEmpty
            $script:raisonSansMicro | Should Match 'OOTA_SANS_VOIX'
        } finally { $env:OOTA_SANS_VOIX = $ancien; $env:SSH_CONNECTION = $ancienSsh }
    }
}