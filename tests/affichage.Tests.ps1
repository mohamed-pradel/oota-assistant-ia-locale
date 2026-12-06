# Tests de l'affichage de la fenêtre d'oOTA (modules\affichage.ps1, 02/12/2026 : les 10 points de l'utilisateur). Les fonctions sont
# « pures » (texte en entrée, texte en sortie) : elles se testent sans console. Les essais physiques (vraie fenêtre, captures)
# sont dans le journal du projet.
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_tests_affichage.json'
$ancienDossier = Get-Location
. (Join-Path $projet 'assistant.ps1')
Set-Location $ancienDossier
$e = [char]27

Describe 'Affichage 1 et 2 : lignes pliées entre deux mots, listes alignées' {
    It 'un long paragraphe est coupé entre deux mots, jamais au milieu, avec la marge de 2 espaces' {
        $t = Plier-Morceau 'Si cela ne fonctionne pas, essaie un tournevis plat en insérant la pointe dans le trou de la serrure doucement.' 40 (Nouvel-Etat-Pliage 0)
        $lignes = $t -split "`n"
        foreach ($l in $lignes) { $l.Length | Should BeLessThan 40 }
        ($lignes | ForEach-Object { $_.Trim() }) -join ' ' | Should Be 'Si cela ne fonctionne pas, essaie un tournevis plat en insérant la pointe dans le trou de la serrure doucement.'
        foreach ($l in $lignes) { $l | Should Match '^  \S' }   # la marge, aussi sur les lignes suivantes
    }
    It 'la suite d''un point de liste s''aligne sous son texte ; « 3.Salade » reçoit son espace ; « 3.5 » ne bouge pas' {
        $t = Plier-Morceau '3.Salade d''œufs au poulet : cuire des œufs durs, couper du poulet en dés et ajouter des tomates.' 40 (Nouvel-Etat-Pliage 0)
        $l = $t -split "`n"
        $l[0] | Should Match '^  3\. Salade'
        $l[1] | Should Match '^     \S'   # 2 (marge) + 3 (« 3. ») : sous le texte du point
        (Plier-Morceau 'Version 3.5 du logiciel' 80 (Nouvel-Etat-Pliage 0)) | Should Be '  Version 3.5 du logiciel'
        $p = Plier-Morceau '  • un point à puce assez long pour passer sur la ligne suivante de la fenêtre' 40 (Nouvel-Etat-Pliage 0)
        ($p -split "`n")[1] | Should Match '^    \S'
    }
    It 'les couleurs et les liens ne comptent pas dans la largeur ; un texte qui a déjà un retrait le garde' {
        Longueur-Visible "$e[1;38;2;0;255;231mOmelette$e[0m" | Should Be 8
        Longueur-Visible "$e]8;;file:///C:/x$e\C:\x$e]8;;$e\" | Should Be 4
        Longueur-Visible "${e}7${e}Pq#0;2;0;0;0~~$e\${e}8$e[2C" | Should Be 2   # une icône : 2 colonnes
        Plier-Morceau '    code indenté' 80 (Nouvel-Etat-Pliage 0) | Should Be '    code indenté'
    }
    It 'un morceau écrit en plusieurs fois (réponse au fil de l''eau) se plie comme un seul' {
        $et = Nouvel-Etat-Pliage 0
        $a = Plier-Morceau 'Voici une première partie de la phrase, ' 30 $et
        $b = Plier-Morceau 'et la suite arrive ensuite dans un second morceau.' 30 $et
        foreach ($l in (($a + $b) -split "`n")) { $l.TrimEnd().Length | Should BeLessThan 30 }
    }
}
Describe 'Affichage 3 et 5 : la ligne entre deux échanges, avec les infos' {
    It 'la ligne a la bonne largeur, avec les infos au milieu ; coupée proprement si elle est trop longue' {
        $t = Texte-Barre @('chargé : qwen3-8b-libre', 'voix non (F4)', $null, 'F1 aide') 80
        $t.Length | Should Be 79
        $t | Should Match '^── chargé : qwen3-8b-libre · voix non \(F4\) · F1 aide ─+$'
        $long = Texte-Barre @(('x' * 200)) 60
        $long.Length | Should Be 59
        $long | Should Match '…'
    }
}
Describe 'Affichage 4 : la ligne d''état' {
    It 'le message sans parenthèses, le temps écoulé, coupé à la largeur ; le signe tourne' {
        $t = Texte-Statut '  (Lecture de la page : https://www.exemple.fr/une/adresse/tres/longue/qui/depasse/la/largeur/de/la/fenetre)' 19.4 0 60
        $t.Length | Should BeLessThan 61
        $t | Should Match '^  . Lecture de la page : https'
        $t | Should Match '… · 19 s$'
        (Texte-Statut '(a)' 1 1 60) | Should Not Be (Texte-Statut '(a)' 1 2 60)
    }
    It 'seuls les messages gris d''avancement, avant la réponse, vont sur la ligne d''état' {
        $script:statutActif = $true; $script:contenuVu = $false
        try {
            Est-Message-Avancement '  (je lis la page…)' @{ ForegroundColor = [ConsoleColor]::DarkGray } | Should Be $true
            Est-Message-Avancement '  → Réponse directe' @{ ForegroundColor = [ConsoleColor]::DarkCyan } | Should Be $false
            Est-Message-Avancement 'Mon capitaine, voici' @{} | Should Be $false
            Est-Message-Avancement '  (je lis…)' @{ ForegroundColor = [ConsoleColor]::DarkGray; NoNewline = $true } | Should Be $false
            $script:contenuVu = $true   # la réponse a commencé : « (réponse de 8B · 30 s) » s'affiche normalement
            Est-Message-Avancement '  (réponse de 8B · 30 s)' @{ ForegroundColor = [ConsoleColor]::DarkGray } | Should Be $false
        } finally { $script:statutActif = $false; $script:contenuVu = $false }
    }
}
Describe 'Affichage 6 : raccourcis' {
    It 'Tab complète un nom de fichier commencé (le plus long début commun s''il y en a plusieurs), sinon ne fait rien' {
        $d = Join-Path $TestDrive 'Bureau'; New-Item -ItemType Directory -Force $d | Out-Null
        foreach ($n in 'facture-plombier-2024.pdf', 'facture-plombier-2025.pdf', 'photo vacances.jpg') { Set-Content (Join-Path $d $n) 'x' }
        Completer-Fichier 'résume moi phot' @($d) | Should Be 'résume moi photo vacances.jpg'
        Completer-Fichier 'ouvre factu' @($d) | Should Be 'ouvre facture-plombier-202'
        Completer-Fichier 'bonjour zz' @($d) | Should Be $null
        Completer-Fichier "lis $d\pho" | Should Be "lis $d\photo vacances.jpg"
        Completer-Fichier '!exp' @($d) | Should Be $null   # une commande : le menu habituel
    }
    It 'Ctrl+C copie la dernière réponse sans les marques du Markdown' {
        Texte-A-Copier ("## Titre`n**Omelette** : " + '`bon`' + " plat`n* point") | Should Be "Titre`nOmelette : bon plat`n- point"
    }
    It 'la saisie qui remplit EXACTEMENT la ligne n''est pas encore sur la ligne suivante (le curseur attend)' {
        Lignes-Saisie 6 94 100 | Should Be 0    # 100 caractères pile : le curseur reste au bout de la 1re ligne
        Lignes-Saisie 6 95 100 | Should Be 1
        Lignes-Saisie 6 10 100 | Should Be 0
        Lignes-Saisie 0 200 100 | Should Be 1
    }
}
Describe 'Affichage 7 : chemins cliquables' {
    It 'un chemin qui existe devient un lien (Ctrl+clic), espaces comprises ; un chemin qui n''existe pas reste du texte' {
        $f = Join-Path $TestDrive 'mon dossier\note.txt'; New-Item -ItemType Directory -Force (Split-Path $f) | Out-Null; Set-Content $f 'x'
        $r = Liens-Fichiers "je l'ai mis dans $f, ouvre-le"
        $r | Should Match ([regex]::Escape("$e]8;;file:///") + '.*mon%20dossier/note\.txt' + [regex]::Escape("$e\$f$e]8;;$e\") + ', ouvre-le')
        Liens-Fichiers 'rien dans C:\nexistepas\zz.txt ici' | Should Be 'rien dans C:\nexistepas\zz.txt ici'
    }
}
Describe 'Affichage 8 : demandes gardées d''un jour à l''autre' {
    It 'gardées dans un fichier (200 au plus, pas deux fois de suite), jamais un mot de passe ni une carte' {
        $f = Join-Path $TestDrive 'saisies.txt'
        Ajouter-Saisie-Fichier 'quelle heure est-il' $f; Ajouter-Saisie-Fichier 'quelle heure est-il' $f; Ajouter-Saisie-Fichier 'la météo à Lyon' $f
        Ajouter-Saisie-Fichier 'mon mot de passe wifi est abcd1234' $f; Ajouter-Saisie-Fichier 'mon code pin : 1234' $f
        @(Charger-Saisies-Fichier $f) -join '|' | Should Be 'quelle heure est-il|la météo à Lyon'
        1..210 | ForEach-Object { Ajouter-Saisie-Fichier "demande $_" $f }
        @(Charger-Saisies-Fichier $f).Count | Should Be 200
    }
}
Describe 'Affichage 9 : pause des longues réponses' {
    It 'une pause par écran plein (4 lignes de marge), jamais dans une fenêtre minuscule' {
        Doit-Faire-Pause 25 30 | Should Be $false
        Doit-Faire-Pause 26 30 | Should Be $true
        Doit-Faire-Pause 50 10 | Should Be $false
    }
}
Describe 'Affichage 10 : thèmes' {
    It 'les couleurs suivent le thème ; « sombre » ne change rien ; le choix est retenu' {
        $ancien = $script:themeActuel; $ancienF = $script:fichierInterface
        $script:fichierInterface = Join-Path $TestDrive 'interface.json'
        try {
            $script:themeActuel = 'sombre'; Couleur-Theme ([ConsoleColor]::DarkGray) | Should Be ([ConsoleColor]::DarkGray)
            Commande-Theme '!theme contraste' 6>$null | Should Be $true
            Couleur-Theme ([ConsoleColor]::DarkGray) | Should Be ([ConsoleColor]::Gray)
            Accent-Theme "$e[38;2;0;255;231mx" | Should Be "$e[38;2;120;255;255mx"
            $script:themeActuel = 'sombre'; Charger-Theme; $script:themeActuel | Should Be 'contraste'
            Commande-Theme '!theme inconnu' 6>$null | Should Be $true   # montre la liste, ne change rien
            $script:themeActuel | Should Be 'contraste'
            Commande-Theme 'quel thème choisir pour mon exposé' | Should Be $false
        } finally { $script:themeActuel = $ancien; $script:fichierInterface = $ancienF }
    }
}
Describe 'Affichage : rien ne change hors d''une vraie fenêtre' {
    It 'en test, en banc, en -Question : l''écriture d''origine (pas de pliage, pas de ligne d''état)' {
        Affichage-Actif | Should Be $false
    }
}
