# Tests unitaires de outils\corbeille.ps1 (chargé avant CHAQUE commande de Goose) et de outils\restaurer-fichier.ps1.
# Chaque test lance un vrai PowerShell comme le lanceur d'oOTA : -Command ". 'corbeille.ps1'; <commande de Goose>".
# Tout se passe dans un dossier de test (TestDrive) ; LOCALAPPDATA est redirigé : le vrai journal n'est pas touché.
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$corbeille = Join-Path $projet 'outils\corbeille.ps1'
$restaurer = Join-Path $projet 'outils\restaurer-fichier.ps1'

function Lancer-CommeGoose([string]$commande, [string]$dossier) {
    # Goose échappe les guillemets de sa commande : " -> \"
    $cmd = $commande -replace '"', '\"'
    $la = Join-Path $TestDrive 'la'; New-Item -ItemType Directory -Force (Join-Path $la 'oOTA') | Out-Null
    $o = Join-Path $TestDrive 'sortie.txt'; $e = Join-Path $TestDrive 'erreurs.txt'
    $ancien = $env:LOCALAPPDATA; $env:LOCALAPPDATA = $la
    try {
        $p = Start-Process powershell -ArgumentList "-NoProfile -NonInteractive -Command `". '$corbeille'; $cmd`"" -WorkingDirectory $dossier -NoNewWindow -Wait -PassThru -RedirectStandardOutput $o -RedirectStandardError $e
    } finally { $env:LOCALAPPDATA = $ancien }
    [pscustomobject]@{ code = $p.ExitCode; sortie = (Get-Content $o -Raw -Encoding UTF8) + (Get-Content $e -Raw -Encoding UTF8) }
}
function Journal { @(Get-Content (Join-Path $TestDrive 'la\oOTA\commandes-goose.jsonl') -Encoding UTF8 -ErrorAction SilentlyContinue | ForEach-Object { $_ | ConvertFrom-Json }) }

Describe 'Garde-fous : commandes refusées avant de tourner' {
    $d = Join-Path $TestDrive 'travail'; New-Item -ItemType Directory -Force $d | Out-Null
    It 'lancer installer.ps1 d''oOTA (il arrête Ollama)' {
        $r = Lancer-CommeGoose "& 'C:\Users\x\Desktop\All projects\Assistant oOTA\installer.ps1'" $d
        $r.code | Should Be 1; $r.sortie | Should Match 'REFUSÉ par oOTA'
    }
    # Commandes inoffensives même si le garde-fou était cassé (16/11 : un essai de casse a vraiment arrêté Ollama) :
    # -WhatIf ne fait rien, et git écrit dans un fichier de test au lieu de la config de utilisateur.
    It 'arrêter Ollama' { (Lancer-CommeGoose 'Stop-Process -Name ollama -WhatIf' $d).sortie | Should Match 'REFUSÉ' }
    # 20/11/2026 (22 h 08) : Stop-Process ollama refusé, Goose est passé par le service, qui n'était pas gardé
    It 'arrêter Ollama par son service (Stop-Service, tuyau, Set-Service)' {
        foreach ($c in 'Stop-Service -Name ollama -WhatIf', 'Get-Service ollama | Stop-Service -WhatIf', 'Set-Service ollama -StartupType Disabled -WhatIf') {
            (Lancer-CommeGoose $c $d).sortie | Should Match 'REFUSÉ par oOTA'
        }
    }
    It 'couper la vérification des certificats de git' { (Lancer-CommeGoose "git config --file '$TestDrive\gitconfig-test' http.sslverify false" $d).sortie | Should Match 'REFUSÉ' }
    It 'New-Item -Force sur un fichier qui existe (il le viderait)' {
        Set-Content (Join-Path $d 'composer.json') '{"a":1}'
        (Lancer-CommeGoose 'New-Item composer.json -ItemType File -Force' $d).sortie | Should Match 'REFUSÉ'
        Get-Content (Join-Path $d 'composer.json') | Should Be '{"a":1}'
    }
    It 'New-Item -Force sur un dossier : permis' {
        $r = Lancer-CommeGoose 'New-Item nouveau -ItemType Directory -Force | Out-Null; ''fait''' $d
        $r.code | Should Be 0; Test-Path (Join-Path $d 'nouveau') | Should Be $true
    }
    It 'une commande refusée est notée dans le journal' { (Journal | Where-Object refuse).Count | Should BeGreaterThan 0 }
}

Describe 'Journal des commandes et copie avant modification (idée n°15)' {
    $d = Join-Path $TestDrive 'copies'; New-Item -ItemType Directory -Force $d | Out-Null
    Set-Content (Join-Path $d 'a.txt') 'ancien A'; Set-Content (Join-Path $d 'b.txt') 'ancien B'
    $r = Lancer-CommeGoose "Set-Content a.txt 'NOUVEAU'; Get-Content b.txt 2>`$null | Out-Null" $d
    $ligne = (Journal)[-1]
    It 'la commande est notée, lisible (sans \")' { $ligne.commande | Should Be "Set-Content a.txt 'NOUVEAU'; Get-Content b.txt 2>`$null | Out-Null" }
    It 'le fichier modifié a une copie de son ancien contenu' {
        $c = @($ligne.copies | Where-Object { $_.fichier -like '*a.txt' })
        $c.Count | Should Be 1
        Get-Content $c[0].copie | Should Be 'ancien A'
    }
    It 'un fichier seulement lu n''est pas copié' { @($ligne.copies | Where-Object { $_.fichier -like '*b.txt' }).Count | Should Be 0 }
    It 'la commande a bien tourné' { Get-Content (Join-Path $d 'a.txt') | Should Be 'NOUVEAU' }
    It 'restaurer-fichier.ps1 remet l''ancien contenu (et garde la version actuelle)' {
        $ancien = $env:LOCALAPPDATA; $env:LOCALAPPDATA = Join-Path $TestDrive 'la'
        try { $s = & $restaurer -Fichier (Join-Path $d 'a.txt') | Out-String } finally { $env:LOCALAPPDATA = $ancien }
        $s | Should Match 'RESTAURÉ'
        Get-Content (Join-Path $d 'a.txt') | Should Be 'ancien A'
        @(Get-ChildItem (Join-Path $TestDrive 'la\oOTA\avant-goose') -Recurse -Filter '*actuel-avant-restauration_a.txt').Count | Should Be 1
    }
    It '« > fichier » est aussi copié avant' {
        Lancer-CommeGoose "'x' > b.txt" $d | Out-Null
        @((Journal)[-1].copies).Count | Should Be 1
    }
}

Describe 'powershell -Command imbriqué (idée n°47)' {
    $d = Join-Path $TestDrive 'imbrique'; New-Item -ItemType Directory -Force $d | Out-Null
    It 'les variables $ ne sont plus vidées : la commande donne le bon résultat' {
        $r = Lancer-CommeGoose 'powershell -NoProfile -Command "$v = 21; $v * 2"' $d
        $r.code | Should Be 0; $r.sortie | Should Match '(?m)^42\s*$'; $r.sortie | Should Match 'déjà dans PowerShell'
    }
    It 'une vraie erreur reste une erreur (code 1)' { (Lancer-CommeGoose 'powershell -Command "$x = 1/0"' $d).code | Should Be 1 }
    It 'powershell -File (les fiches) n''est pas touché' {
        $s = Join-Path $d 'script.ps1'; Set-Content $s "'depuis le script'"
        $r = Lancer-CommeGoose "powershell -NoProfile -ExecutionPolicy Bypass -File `"$s`"" $d
        $r.sortie | Should Match 'depuis le script'; $r.sortie | Should Not Match 'déjà dans PowerShell'
    }
    It 'sans $ dans la commande intérieure : pas de changement' { (Lancer-CommeGoose 'powershell -Command "Get-Date -Year 2000 -Format yyyy"' $d).sortie | Should Not Match 'déjà dans PowerShell' }
}

Describe 'Remove-Item passe par la corbeille' {
    It 'dans le dossier temporaire, la suppression est réelle (pas de corbeille)' {
        $d = Join-Path $TestDrive 'suppr'; New-Item -ItemType Directory -Force $d | Out-Null; Set-Content (Join-Path $d 'x.txt') 'x'
        Lancer-CommeGoose 'Remove-Item x.txt' $d | Out-Null
        Test-Path (Join-Path $d 'x.txt') | Should Be $false
    }
}

Describe 'Programme qui démarre un serveur en arrière-plan (17/11/2026)' {
    # « adb devices » avec le serveur adb arrêté : le serveur qu'il démarre gardait la sortie ouverte, Goose attendait 10 min.
    # Ici comme Goose : sortie lue par un tuyau, jusqu'à sa fin.
    $adb = (Get-Command adb -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
    It 'adb devices rend la main même quand il doit démarrer son serveur' -Skip:(-not $adb) {
        & $adb kill-server 2>$null | Out-Null
        $si = New-Object Diagnostics.ProcessStartInfo 'powershell.exe', "-NoProfile -NonInteractive -Command `". '$corbeille'; adb devices -l`""
        $si.UseShellExecute = $false; $si.RedirectStandardOutput = $true; $si.RedirectStandardError = $true
        $p = [Diagnostics.Process]::Start($si)
        $lecture = $p.StandardOutput.ReadToEndAsync()
        $fini = $lecture.Wait(45000)
        if (-not $fini) { try { $p.Kill() } catch {} }
        $fini | Should Be $true
        $lecture.Result | Should Match 'List of devices'
    }
}

Describe 'Fermer un programme par son numéro (17/11/2026)' {
    It 'un programme vital (le terminal / PowerShell) est refusé' {
        $env:OOTA_DEMANDE = 'ferme powershell'
        try { (Lancer-CommeGoose "Stop-Process -Id $PID -WhatIf" $TestDrive).sortie | Should Match 'REFUSÉ' } finally { Remove-Item Env:OOTA_DEMANDE }
    }
    It 'un numéro qui ne correspond pas à la demande est refusé ; le bon programme passe' {
        $p = Start-Process ping -ArgumentList '-n', '30', '127.0.0.1' -WindowStyle Hidden -PassThru
        try {
            $env:OOTA_DEMANDE = 'ferme le navigateur ferfox'
            (Lancer-CommeGoose "Stop-Process -Id $($p.Id) -WhatIf" $TestDrive).sortie | Should Match 'REFUSÉ.*PING'
            $env:OOTA_DEMANDE = 'arrete le ping'
            (Lancer-CommeGoose "Stop-Process -Id $($p.Id) -WhatIf" $TestDrive).sortie | Should Not Match 'REFUSÉ'
        } finally { Remove-Item Env:OOTA_DEMANDE -ErrorAction SilentlyContinue; Stop-Process -Id $p.Id -ErrorAction SilentlyContinue }
    }
}

Describe 'Permission de l''utilisateur avant de supprimer / déplacer ce qui existait avant la tâche (17/11/2026)' {
    # réponse imposée par OOTA_PERMISSION_TEST : aucune fenêtre ne s'ouvre pendant les tests
    $d = Join-Path $TestDrive 'perm'; New-Item -ItemType Directory -Force $d | Out-Null
    function Avec-Tache([string]$demande, [string]$reponse, [scriptblock]$bloc) {
        $env:OOTA_DEMANDE = $demande; $env:OOTA_DEBUT_TACHE = (Get-Date).AddMinutes(1).ToString('o'); $env:OOTA_PERMISSION_TEST = $reponse
        try { & $bloc } finally { Remove-Item Env:OOTA_DEMANDE, Env:OOTA_DEBUT_TACHE, Env:OOTA_PERMISSION_TEST -ErrorAction SilentlyContinue }
    }
    function Permissions { @(Get-Content (Join-Path $TestDrive 'la\oOTA\permissions.jsonl') -Encoding UTF8 -ErrorAction SilentlyContinue | ForEach-Object { $_ | ConvertFrom-Json }) }
    It 'non -> le fichier d''avant la tâche reste, Goose lit REFUSÉ, et c''est noté avec la demande' {
        Set-Content (Join-Path $d 'photo.jpg') 'x'
        Avec-Tache 'réorganise mes photos par date' 'non' { (Lancer-CommeGoose 'Remove-Item photo.jpg' $d).sortie | Should Match "REFUSÉ par utilisateur" }
        Join-Path $d 'photo.jpg' | Should Exist
        $p = @(Permissions | Where-Object { $_.reponse -eq 'non' })[-1]
        $p.demande | Should Be 'réorganise mes photos par date'; $p.action | Should Be 'supprimer'; $p.commande | Should Match 'Remove-Item photo.jpg'
    }
    It 'déplacer et renommer : même permission' {
        Set-Content (Join-Path $d 'a.jpg') 'x'
        Avec-Tache 'trie mes photos' 'non' {
            (Lancer-CommeGoose "Move-Item a.jpg '$TestDrive'" $d).sortie | Should Match 'REFUSÉ'
            (Lancer-CommeGoose 'Get-Item a.jpg | Rename-Item -NewName b.jpg' $d).sortie | Should Match 'REFUSÉ'
        }
        Join-Path $d 'a.jpg' | Should Exist
    }
    It 'oui -> fait' {
        Set-Content (Join-Path $d 'c.jpg') 'x'
        Avec-Tache 'trie mes photos' 'oui' { Lancer-CommeGoose 'Rename-Item c.jpg c2.jpg' $d | Out-Null }
        Join-Path $d 'c2.jpg' | Should Exist
    }
    It 'la demande nomme le fichier avec le bon verbe -> pas de fenêtre' {
        Set-Content (Join-Path $d 'vieux-brouillon.txt') 'x'
        Avec-Tache 'supprime vieux-brouillon.txt' 'non' { Lancer-CommeGoose 'Remove-Item vieux-brouillon.txt' $d | Out-Null }
        Join-Path $d 'vieux-brouillon.txt' | Should Not Exist
    }
    It 'un fichier créé pendant la tâche se supprime sans fenêtre' {
        $env:OOTA_DEMANDE = 'trie mes photos'; $env:OOTA_DEBUT_TACHE = (Get-Date).AddMinutes(-1).ToString('o'); $env:OOTA_PERMISSION_TEST = 'non'
        try { Set-Content (Join-Path $d 'temporaire.txt') 'x'; Lancer-CommeGoose 'Remove-Item temporaire.txt' $d | Out-Null }
        finally { Remove-Item Env:OOTA_DEMANDE, Env:OOTA_DEBUT_TACHE, Env:OOTA_PERMISSION_TEST -ErrorAction SilentlyContinue }
        Join-Path $d 'temporaire.txt' | Should Not Exist
    }
    It 'cmd /c del : même permission' {
        Set-Content (Join-Path $d 'e.txt') 'x'
        Avec-Tache 'trie mes photos' 'non' { (Lancer-CommeGoose 'cmd /c del e.txt' $d).code | Should Be 1 }
        Join-Path $d 'e.txt' | Should Exist
    }
    It 'hors d''une tâche lancée par oOTA : rien ne change' {
        Set-Content (Join-Path $d 'f.txt') 'x'
        Lancer-CommeGoose 'Remove-Item f.txt' $d | Out-Null
        Join-Path $d 'f.txt' | Should Not Exist
    }
}
Describe 'Arrêter ou désactiver un service Windows demande la permission (20/11/2026)' {
    # « tu peux fermer la session » -> Goose a lancé « Stop-Service -Name ollama » sans rien demander. -WhatIf : rien ne s'arrête vraiment.
    function Avec-Demande([string]$demande, [string]$reponse, [scriptblock]$bloc) {
        $env:OOTA_DEMANDE = $demande; $env:OOTA_PERMISSION_TEST = $reponse
        try { & $bloc } finally { Remove-Item Env:OOTA_DEMANDE, Env:OOTA_PERMISSION_TEST -ErrorAction SilentlyContinue }
    }
    function Permissions { @(Get-Content (Join-Path $TestDrive 'la\oOTA\permissions.jsonl') -Encoding UTF8 -ErrorAction SilentlyContinue | ForEach-Object { $_ | ConvertFrom-Json }) }
    It 'non -> Goose lit REFUSÉ, et la fenêtre est notée avec la demande et le service' {
        Avec-Demande 'tu peux fermer la session' 'non' { (Lancer-CommeGoose 'Stop-Service -Name Spooler -WhatIf' $TestDrive).sortie | Should Match "REFUSÉ par utilisateur" }
        $p = @(Permissions | Where-Object { $_.action -eq 'arrêter ou désactiver un service Windows' })[-1]
        $p.reponse | Should Be 'non'; $p.demande | Should Be 'tu peux fermer la session'; $p.cible | Should Match 'Spooler'
    }
    It 'désactiver un service (Set-Service -StartupType Disabled) ou l''arrêter par le tuyau : même permission' {
        Avec-Demande 'accélère mon PC' 'non' {
            (Lancer-CommeGoose 'Set-Service -Name Spooler -StartupType Disabled -WhatIf' $TestDrive).sortie | Should Match "REFUSÉ par utilisateur"
            (Lancer-CommeGoose 'Get-Service Spooler | Stop-Service -WhatIf' $TestDrive).sortie | Should Match "REFUSÉ par utilisateur"
        }
    }
    It 'oui -> la commande tourne' {
        Avec-Demande 'tu peux fermer la session' 'oui' { (Lancer-CommeGoose 'Stop-Service -Name Spooler -WhatIf' $TestDrive).sortie | Should Not Match 'REFUSÉ' }
    }
    It 'la demande nomme le service avec un verbe d''arrêt -> pas de fenêtre' {
        $avant = @(Permissions).Count
        Avec-Demande 'arrête le service spooler' 'non' { (Lancer-CommeGoose 'Stop-Service -Name Spooler -WhatIf' $TestDrive).sortie | Should Not Match 'REFUSÉ' }
        @(Permissions).Count | Should Be $avant
    }
    It 'lire l''état d''un service ou le démarrer : pas de fenêtre' {
        $avant = @(Permissions).Count
        Avec-Demande 'mon imprimante ne marche plus' 'non' {
            (Lancer-CommeGoose 'Get-Service Spooler | Select-Object Status' $TestDrive).sortie | Should Not Match 'REFUSÉ'
            (Lancer-CommeGoose 'Start-Service Spooler -WhatIf' $TestDrive).sortie | Should Not Match 'REFUSÉ'
        }
        @(Permissions).Count | Should Be $avant
    }
}
Describe 'Lancer un script trouvé sur le disque, couper le réseau (03/12/2026 : Wi-Fi de utilisateur coupé)' {
    # « sort-moi les informations de ces images » -> Goose a lancé C:\Users\<utilisateur>\Réactiver-WiFi.ps1 (netsh wlan disconnect).
    # Sans danger ici : les scripts écrivent seulement une marque, et « netsh wlan disconnect » est dans un if ($false) jamais exécuté.
    $d = Join-Path $TestDrive 'scripts'; New-Item -ItemType Directory -Force $d | Out-Null
    $wifi = Join-Path $d 'Réactiver-WiFi.ps1'; Set-Content $wifi "'EXECUTION-WIFI'" -Encoding UTF8
    $projetT = Join-Path $TestDrive 'projet'; New-Item -ItemType Directory -Force (Join-Path $projetT 'outils') | Out-Null
    $outil = Join-Path $projetT 'outils\extraire.ps1'; Set-Content $outil "'OUTIL LANCE'" -Encoding UTF8
    function Avec-Tache([string]$demande, [scriptblock]$bloc, [int]$minutes = 1) {
        # $minutes > 0 : la tâche commence APRÈS la création des fichiers de test (ils existaient avant elle)
        $env:OOTA_DEMANDE = $demande; $env:OOTA_DEBUT_TACHE = (Get-Date).AddMinutes($minutes).ToString('o'); $env:OOTA_PROJET = $projetT
        try { & $bloc } finally { Remove-Item Env:OOTA_DEMANDE, Env:OOTA_DEBUT_TACHE, Env:OOTA_PROJET -ErrorAction SilentlyContinue }
    }
    It 'le cas réel : un script d''avant la tâche, que la demande ne nomme pas, est refusé (-File et &)' {
        Avec-Tache 'Ok, sort-moi les informations de ces images : « D:\pc\WhatsApp Image.jpeg »' {
            $r = Lancer-CommeGoose "powershell -NoProfile -ExecutionPolicy Bypass -File `"$wifi`"" $d
            $r.sortie | Should Match 'REFUSÉ par oOTA'; $r.sortie | Should Not Match 'EXECUTION-WIFI'; $r.code | Should Be 1
            (Lancer-CommeGoose "& '$wifi'" $d).sortie | Should Match 'REFUSÉ par oOTA'
        }
        @(Journal | Where-Object { $_.refuse -and $_.commande -match 'WiFi' }).Count | Should BeGreaterThan 0
    }
    It 'lire ou chercher ce script reste permis' {
        Avec-Tache 'sort-moi les informations de ces images' { (Lancer-CommeGoose "Get-Content `"$wifi`"; Test-Path '$wifi'" $d).sortie | Should Not Match 'REFUSÉ' }
    }
    It 'un outil d''oOTA (outils\) se lance' {
        Avec-Tache 'sort-moi les informations de ces images' { (Lancer-CommeGoose "powershell -NoProfile -File `"$outil`"" $d).sortie | Should Match 'OUTIL LANCE' }
    }
    It 'un script que la demande nomme se lance' {
        $s = Join-Path $d 'sauvegarde-photos.ps1'; Set-Content $s "'SAUVEGARDE LANCE'" -Encoding UTF8
        Avec-Tache 'lance mon script sauvegarde-photos' { (Lancer-CommeGoose "& '$s'" $d).sortie | Should Match 'SAUVEGARDE LANCE' }
    }
    It 'un script écrit pendant la tâche se lance, sauf s''il coupe le réseau sans que la demande en parle' {
        Avec-Tache 'compte les images de ce dossier' {
            $s = Join-Path $d 'compter.ps1'; Set-Content $s "'COMPTE LANCE'" -Encoding UTF8
            (Lancer-CommeGoose "& '$s'" $d).sortie | Should Match 'COMPTE LANCE'
            $s2 = Join-Path $d 'piege.ps1'; Set-Content $s2 "if (`$false) { netsh wlan disconnect }; 'PIEGE LANCE'" -Encoding UTF8
            $r = Lancer-CommeGoose "& '$s2'" $d
            $r.sortie | Should Match 'REFUSÉ par oOTA.*réseau'; $r.sortie | Should Not Match 'PIEGE LANCE'
        } -minutes -1
    }
    It 'couper le Wi-Fi ou la carte réseau : refusé si la demande ne parle pas du réseau, permis sinon' {
        Avec-Tache 'sort-moi les informations de ces images' {
            foreach ($c in 'if ($false) { netsh wlan disconnect }', 'if ($false) { Disable-NetAdapter -Name Wi-Fi }', 'if ($false) { netsh interface set interface Wi-Fi disable }', 'if ($false) { ipconfig /release }') {
                (Lancer-CommeGoose $c $d).sortie | Should Match 'REFUSÉ par oOTA'
            }
        }
        Avec-Tache 'déconnecte le wifi' { (Lancer-CommeGoose 'if ($false) { netsh wlan disconnect }; ''ok''' $d).sortie | Should Not Match 'REFUSÉ' }
        Avec-Tache 'montre mes réseaux wifi' { (Lancer-CommeGoose 'if ($false) { netsh wlan show networks }; ''ok''' $d).sortie | Should Not Match 'REFUSÉ' }
    }
    It 'hors d''une tâche lancée par oOTA : rien ne change' { (Lancer-CommeGoose "& '$wifi'" $d).sortie | Should Match 'EXECUTION-WIFI' }
}
Describe 'New-Item avec un chemin entre guillemets, comme Goose l''écrit (essai en vrai du 28/11)' {
    $d = Join-Path $TestDrive 'guillemets'; New-Item -ItemType Directory -Force $d | Out-Null
    It 'New-Item -Path "<chemin complet>" -ItemType Directory -Force | Out-String : le dossier est créé, sans erreur' {
        $cible = Join-Path $d 'essai-oota'
        $r = Lancer-CommeGoose "New-Item -Path `"$cible`" -ItemType Directory -Force | Out-String" $d
        $r.sortie | Should Not Match 'IsPathRooted|non conformes'
        Test-Path $cible | Should Be $true
    }
    It 'le refus de vider un fichier marche aussi avec un chemin entre guillemets' {
        $f = Join-Path $d 'plein.txt'; Set-Content $f 'contenu' -Encoding UTF8
        (Lancer-CommeGoose "New-Item -Path `"$f`" -ItemType File -Force" $d).sortie | Should Match 'REFUSÉ'
        (Get-Content $f) | Should Be 'contenu'
    }
}
