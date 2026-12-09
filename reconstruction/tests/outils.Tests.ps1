# Tests des OUTILS d'oOTA (outils\*.ps1) et du serveur MCP « pc » de Goose, SANS IA (16/11/2026).
# Sur des dossiers, fichiers, projets et un petit site préparés dans le dossier de test (TestDrive). Lecture seule sur le PC,
# sauf un petit serveur web local (port 18766-18767) lancé puis arrêté par les tests.
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$o = Join-Path (Split-Path $ici) 'outils'
$python = 'C:\Python314\python.exe'
function Lancer-Outil([string]$script, [hashtable]$p) {
    # avec powershell -File, une option sans valeur s'écrit seule (« -Lister »), pas « -Lister True »
    $a = @(foreach ($k in $p.Keys) { if ($p[$k] -is [bool]) { if ($p[$k]) { "-$k" } } else { "-$k"; [string]$p[$k] } })
    (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o $script) @a 2>&1 | ForEach-Object { "$_" }) -join "`n"
}
function Arreter-Port([int]$port) { Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue | ForEach-Object { Stop-Process -Id $_.OwningProcess -Force -ErrorAction SilentlyContinue } }

Describe 'mesurer-fichiers.ps1 : le programme compte, pas le modèle' {
    $d = Join-Path $TestDrive 'mesure'; New-Item -ItemType Directory -Force (Join-Path $d 'sous') | Out-Null
    [IO.File]::WriteAllBytes((Join-Path $d 'gros.bin'), (New-Object byte[] 300000)); [IO.File]::WriteAllBytes((Join-Path $d 'moyen.txt'), (New-Object byte[] 20000))
    [IO.File]::WriteAllBytes((Join-Path $d 'sous\petit.txt'), (New-Object byte[] 100))
    It 'compter (sans les sous-dossiers) = 2, et rappelle le total avec = 3' {
        $s = Lancer-Outil 'mesurer-fichiers.ps1' @{ Dossier = $d; Operation = 'compter' }
        $s | Should Match 'RÉSULTAT : 2 fichier'; $s | Should Match 'sous-dossiers.*3 fichier'
    }
    It 'un nom courant suivi d''un sous-dossier (« projet/modules », « projet\modules ») est trouvé (rejeu du 28/11 : « Documents/essai… »)' {
        foreach ($x in 'projet/modules', 'projet\modules') { Lancer-Outil 'mesurer-fichiers.ps1' @{ Dossier = $x; Operation = 'compter' } | Should Match ([regex]::Escape("Dossier : $(Join-Path (Split-Path $ici) 'modules')")) }
    }
    It 'compter avec les sous-dossiers = 3' { Lancer-Outil 'mesurer-fichiers.ps1' @{ Dossier = $d; Operation = 'compter'; SousDossiers = 'oui' } | Should Match 'RÉSULTAT : 3 fichier' }
    It 'filtre .txt = 2' { Lancer-Outil 'mesurer-fichiers.ps1' @{ Dossier = $d; Operation = 'compter'; SousDossiers = 'oui'; Filtre = '.txt' } | Should Match 'RÉSULTAT : 2 fichier' }
    It 'plus gros = gros.bin (293 Ko), puis moyen.txt' {
        $s = Lancer-Outil 'mesurer-fichiers.ps1' @{ Dossier = $d; Operation = 'plus-gros'; SousDossiers = 'oui'; Nombre = 2 }
        $s | Should Match 'le plus gros est gros\.bin \(293 Ko\)'; $s | Should Match 'moyen\.txt : 20 Ko'
    }
    It 'taille totale = 313 Ko pour 3 fichiers' { Lancer-Outil 'mesurer-fichiers.ps1' @{ Dossier = $d; Operation = 'taille'; SousDossiers = 'oui' } | Should Match '313 Ko au total, pour 3 fichier' }
    It 'dossier absent -> ÉCHEC clair (pas un faux 0)' { Lancer-Outil 'mesurer-fichiers.ps1' @{ Dossier = (Join-Path $d 'nope'); Operation = 'compter' } | Should Match '^ÉCHEC : dossier .* introuvable' }
    # Bilan du 18/11/2026 : « les fichiers les plus volumineux sur mon ordinateur » -> l'outil ne visait qu'UN dossier, le modèle a
    # mesuré 4 dossiers un par un et répondu par des dossiers. « ordinateur » = tous les disques, en un seul appel.
    It '« mon ordinateur » + plus-gros -> des FICHIERS de tout le PC (pas des dossiers)' {
        $s = Lancer-Outil 'mesurer-fichiers.ps1' @{ Dossier = 'mon ordinateur'; Operation = 'plus-gros'; SousDossiers = 'oui'; Nombre = 3 }
        $s | Should Match "Dossier : tout l'ordinateur"; $s | Should Match 'RÉSULTAT : le plus gros est .+ \(\d'
        @($s -split "`n" | Where-Object { $_ -match '^  - .+ : [\d,]+ (Go|Mo|Ko) \([A-Z]:\\' }).Count | Should Be 3
    }
    It '« ordinateur » + taille -> place utilisée par disque' { Lancer-Outil 'mesurer-fichiers.ps1' @{ Dossier = 'ordinateur'; Operation = 'taille' } | Should Match 'RÉSULTAT : disque C:\\ : .+ utilisés' }
    It '« ordinateur » + compter -> ÉCHEC qui dit quoi faire (pas un parcours de 3 min)' { Lancer-Outil 'mesurer-fichiers.ps1' @{ Dossier = 'tout le PC'; Operation = 'compter' } | Should Match 'ÉCHEC : sur tout l.ordinateur.+indique un dossier' }
}

Describe 'verifier-code.ps1 : syntaxe vérifiée sans exécuter' {
    $d = Join-Path $TestDrive 'code'; New-Item -ItemType Directory -Force $d | Out-Null
    $cas = @(@('bon.ps1', '$a = 1', 'VALIDE'), @('faux.ps1', 'if ( {', 'SYNTAXE INCORRECTE'), @('bon.json', '{"a":1}', 'VALIDE'), @('faux.json', '{"a":', 'SYNTAXE INCORRECTE'),
             @('bon.py', "print('ok')", 'VALIDE'), @('faux.py', 'def f(:', 'SYNTAXE INCORRECTE'))
    if (Get-Command node -ErrorAction SilentlyContinue) { $cas += , @('faux.js', 'function f( {', 'SYNTAXE INCORRECTE'); $cas += , @('bon.js', 'const a = 1;', 'VALIDE') }
    foreach ($c in $cas) {
        It "$($c[0]) -> $($c[2])" { $f = Join-Path $d $c[0]; Set-Content $f $c[1] -Encoding UTF8; Lancer-Outil 'verifier-code.ps1' @{ Fichier = $f } | Should Match "^$($c[2])" }
    }
    It 'le fichier n''est pas exécuté' {
        $f = Join-Path $d 'temoin.ps1'; $t = Join-Path $d 'NE-DOIT-PAS-EXISTER.txt'; Set-Content $f "Set-Content '$t' 'x'"
        Lancer-Outil 'verifier-code.ps1' @{ Fichier = $f } | Out-Null; Test-Path $t | Should Be $false
    }
}

Describe 'inspecter-projet.ps1 : repérage avant installation' {
    $php = Join-Path $TestDrive 'projet-php'; New-Item -ItemType Directory -Force (Join-Path $php 'public') | Out-Null
    Set-Content (Join-Path $php 'composer.json') '{"require":{"php":">=8.2","symfony/framework-bundle":"7.*","ext-intl":"*"}}'
    $node = Join-Path $TestDrive 'projet-node'; New-Item -ItemType Directory -Force $node | Out-Null
    Set-Content (Join-Path $node 'package.json') '{"name":"x","scripts":{"start":"node index.js"}}'
    It 'Symfony : type, besoins (dont l''extension intl), composer install, lancement avec le routeur d''oOTA' {
        $s = Lancer-Outil 'inspecter-projet.ps1' @{ Dossier = $php }
        $s | Should Match 'TYPE : Symfony'; $s | Should Match 'BESOIN :.*intl'; $s | Should Match 'composer install'; $s | Should Match 'routeur-php\.php'
        $s | Should Match "PROJET : $([regex]::Escape($php))"
    }
    It 'Node : npm install puis npm start' { $s = Lancer-Outil 'inspecter-projet.ps1' @{ Dossier = $node }; $s | Should Match 'TYPE : Node'; $s | Should Match 'npm install'; $s | Should Match 'LANCEMENT : npm start' }
    It 'ne modifie pas le projet (lecture seule)' {
        $avant = @(Get-ChildItem $php -Recurse -Force).Count; Lancer-Outil 'inspecter-projet.ps1' @{ Dossier = $php } | Out-Null
        @(Get-ChildItem $php -Recurse -Force).Count | Should Be $avant
    }
}

Describe 'lancer-en-fond.ps1 + tester-page.ps1 : un vrai petit site' {
    $site = Join-Path $TestDrive 'site'; New-Item -ItemType Directory -Force $site | Out-Null
    Set-Content (Join-Path $site 'index.html') '<html><body>Bonjour oOTA</body></html>' -Encoding UTF8
    Arreter-Port 18766
    $s = Lancer-Outil 'lancer-en-fond.ps1' @{ Programme = $python; Arguments = '-E -P -m http.server 18766 --bind 127.0.0.1'; Dossier = $site; Attendre = '3' }
    try {
        It 'le serveur est lancé, vérifié EN MARCHE, et son port est donné' { $s | Should Match 'ÉTAT : EN MARCHE'; $s | Should Match 'PORTS ÉCOUTÉS : 18766' }
        It 'il dit comment l''arrêter' { $s | Should Match "POUR L'ARRÊTER : Stop-Process -Id \d+" }
        It 'tester-page : la page répond 200' { Lancer-Outil 'tester-page.ps1' @{ Adresse = 'http://127.0.0.1:18766/' } | Should Match 'CODE HTTP : 200' }
        It 'tester-page : une page absente répond 404 (pas « ça marche »)' { Lancer-Outil 'tester-page.ps1' @{ Adresse = 'http://127.0.0.1:18766/nope' } | Should Match 'CODE HTTP : 404' }
    } finally { Arreter-Port 18766 }
    It 'un programme qui s''arrête tout de suite n''est pas annoncé EN MARCHE' {
        Lancer-Outil 'lancer-en-fond.ps1' @{ Programme = $python; Arguments = '-E -P -c "import sys; sys.exit(3)"'; Attendre = '2' } | Should Not Match 'ÉTAT : EN MARCHE'
    }
    It 'tester-page : rien n''écoute -> pas de code 200' { Lancer-Outil 'tester-page.ps1' @{ Adresse = 'http://127.0.0.1:18767/' } | Should Not Match 'CODE HTTP : 200' }
}

Describe 'Serveur MCP « pc » (mcp-pc.ps1) : ce que Goose voit' {
    $d = Join-Path $TestDrive 'mcp'; New-Item -ItemType Directory -Force $d | Out-Null; Set-Content (Join-Path $d 'a.txt') 'a'; Set-Content (Join-Path $d 'b.txt') 'b'
    $requetes = @(
        '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05"}}',
        '{"jsonrpc":"2.0","id":2,"method":"tools/list"}',
        ('{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"mesurer_fichiers","arguments":{"dossier":' + (ConvertTo-Json $d) + ',"operation":"compter"}}}'),
        '{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"outil_invente","arguments":{}}}',
        '{"jsonrpc":"2.0","id":5,"method":"methode_inconnue"}')
    $entree = Join-Path $TestDrive 'mcp-entree.txt'; [IO.File]::WriteAllText($entree, ($requetes -join "`n") + "`n", (New-Object Text.UTF8Encoding $false))
    $sortie = Join-Path $TestDrive 'mcp-sortie.txt'
    Start-Process powershell -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $o 'mcp-pc.ps1')`"" -RedirectStandardInput $entree -RedirectStandardOutput $sortie -NoNewWindow -Wait
    $rep = @{}; foreach ($l in [IO.File]::ReadAllLines($sortie, [Text.Encoding]::UTF8)) { if ($l.Trim()) { $j = $l | ConvertFrom-Json; $rep[[int]$j.id] = $j } }
    It 'initialize répond avec le nom « pc »' { $rep[1].result.serverInfo.name | Should Be 'pc' }
    It 'les 6 outils sont proposés' {
        $noms = @($rep[2].result.tools | ForEach-Object name)
        foreach ($n in 'localiser', 'mesurer_fichiers', 'inspecter_projet', 'lancer_en_fond', 'tester_page', 'php_extensions', 'qui_a_repondu') { $noms -contains $n | Should Be $true }
    }
    It 'chaque outil a une description et un schéma' { foreach ($t in $rep[2].result.tools) { $t.description | Should Not BeNullOrEmpty; $t.inputSchema.type | Should Be 'object' } }
    It 'tools/call mesurer_fichiers lance le vrai script (2 fichiers)' { $rep[3].result.content[0].text | Should Match 'RÉSULTAT : 2 fichier'; $rep[3].result.isError | Should Be $false }
    It 'un outil inventé -> erreur claire' { $rep[4].result.isError | Should Be $true; $rep[4].result.content[0].text | Should Match 'Outil inconnu' }
    It 'une méthode inconnue -> erreur JSON-RPC -32601' { $rep[5].error.code | Should Be -32601 }
}

Describe 'qui-a-repondu.ps1 (refonte, étape B) : qui a fait quoi, lu dans le dossier, jamais deviné' {
    $f = Join-Path $TestDrive 'parcours.jsonl'
    $l1 = '{"numero":4,"demande":"ferme ping","categorie":"action","duree_s":3.2,"etapes":[{"quoi":"decision","qui":"aiguillage (code)","verdict":"direct"},{"quoi":"outil","nom":"fermer_programme","qui":"outil fermer_programme","ok":true,"verdict":"réussi","sortie_courte":"FERMÉ ping"},{"quoi":"juge","sans_ia":true,"ok":true,"qui":"code","verdict":"accepté"}]}'
    $l2 = '{"demande":"banc","banc":true,"etapes":[{"quoi":"goose","modele":"qwen3:8b","commandes":["a"]}]}'
    [IO.File]::WriteAllText($f, "$l1`n$l2`n", (New-Object Text.UTF8Encoding $false))
    It 'la dernière vraie demande (le banc est ignoré) : outil, vérifié par le code' {
        $s = Lancer-Outil 'qui-a-repondu.ps1' @{ Fichier = $f }
        $s | Should Match 'Demande n°4 « ferme ping »'
        $s | Should Match 'outil fermer_programme — réussi'
        $s | Should Match 'En bref : outil fermer_programme · vérifié par le code · 3 s'
        $s | Should Not Match 'banc'
    }
    It 'fichier absent : le dit, sans rien inventer' { Lancer-Outil 'qui-a-repondu.ps1' @{ Fichier = (Join-Path $TestDrive 'absent.jsonl') } | Should Match 'AUCUNE DEMANDE NOTÉE' }
}

Describe 'Outils qui lisent le PC (lecture seule)' {
    It 'sante-disque.ps1 : disques et place libre, avec un état' { $s = Lancer-Outil 'sante-disque.ps1' @{}; $s | Should Match 'Disques physiques'; $s | Should Match 'Place libre'; $s | Should Match 'état Windows' }
    It 'localiser.ps1, carnet VIDE (PC neuf, 20/11) : « projet oOTA » -> son propre dossier, « tes fiches » -> .agents\skills' {
        $env:OOTA_CARNET = Join-Path $env:TEMP "oota_carnet_vide_$PID.json"; Remove-Item $env:OOTA_CARNET -ErrorAction SilentlyContinue
        try {
            Lancer-Outil 'localiser.ps1' @{ Quoi = 'projet oOTA'; SansRetenir = $true } | Should Match "MEILLEUR RÉSULTAT : $([regex]::Escape((Split-Path $ici)))\s"
            Lancer-Outil 'localiser.ps1' @{ Quoi = 'tes fiches'; SansRetenir = $true } | Should Match 'MEILLEUR RÉSULTAT : .*\\\.agents\\skills\s'
        } finally { Remove-Item $env:OOTA_CARNET -ErrorAction SilentlyContinue; $env:OOTA_CARNET = $null }
    }
    It 'localiser.ps1 : « projet oOTA » -> le dossier du projet (sans rien retenir)' { Lancer-Outil 'localiser.ps1' @{ Quoi = 'projet oOTA'; SansRetenir = $true } | Should Match 'MEILLEUR RÉSULTAT : .*Assistant oOTA' }
    It 'trouver-sur-pc.ps1 : « calculatrice » -> calc' {
        if (-not (Test-Path (Join-Path (Split-Path $ici) 'connaissances\carte_machine.md'))) { Set-TestInconclusive 'pas de carte de la machine'; return }
        Lancer-Outil 'trouver-sur-pc.ps1' @{ Quoi = 'calculatrice' } | Should Match '(?i)calc'
    }
    It 'trouver-sur-pc.ps1 : l''aide d''un programme ne passe pas devant le programme (« 7-Zip Help », cas g50 du 29/11)' {
        $c = Join-Path $TestDrive 'carte.md'
        Set-Content $c -Encoding UTF8 -Value @(
            '- APPLI Zorglub Help — compression — lancer : Start-Process "C:\zz\zorglub.chm"',
            '- APPLI Zorglub File Manager — compression — lancer : Start-Process "C:\zz\zfm.exe"')
        $env:OOTA_CARTE = $c
        try {
            $s = (Lancer-Outil 'trouver-sur-pc.ps1' @{ Quoi = 'zorglub' }) -join "`n"
            ($s -split "`n" | Where-Object { $_ -match '^\[' } | Select-Object -First 1) | Should Match 'File Manager'
            $s2 = (Lancer-Outil 'trouver-sur-pc.ps1' @{ Quoi = 'aide zorglub' }) -join "`n"
            ($s2 -split "`n" | Where-Object { $_ -match '^\[' } | Select-Object -First 1) | Should Match 'Help'
        } finally { Remove-Item Env:\OOTA_CARTE -ErrorAction SilentlyContinue }
    }
    It 'php-extensions.ps1 -Lister : liste sans rien changer' {
        if (-not (Get-Command php -ErrorAction SilentlyContinue) -and -not (Test-Path 'C:\Program Files\PHP\php.exe')) { Set-TestInconclusive 'PHP absent'; return }
        Lancer-Outil 'php-extensions.ps1' @{ Lister = $true } | Should Match 'EXTENSIONS ACTIVES :'
    }
}

Describe 'carnet-commandes : la bonne commande au lieu d''une commande inventée (tldr-pages, 17/11/2026)' {
    $carnet = Join-Path (Split-Path $o) 'connaissances\carnet-commandes.json'
    It 'le carnet existe et ne contient aucune commande Linux de Git ni commande interne de cmd' {
        $c = [IO.File]::ReadAllText($carnet, [Text.Encoding]::UTF8) | ConvertFrom-Json
        $c.pages.Count | Should BeGreaterThan 300
        @($c.pages | Where-Object { $_.cle -in 'grep', 'ls', 'cat', 'find', 'sed', 'dir', 'copy', 'del', 'wmic', 'findstr' }).Count | Should Be 0
    }
    $cas = @(@('voir mon adresse ip', 'ipconfig'), @('fermer un processus', 'taskkill'), @('désinstaller une application du téléphone', 'adb-uninstall'),
             @('annuler le dernier commit git', 'git-revert|git-reset'), @('installer un logiciel', 'winget'), @('lister les services', '## sc '))
    foreach ($c in $cas) {
        It "« $($c[0]) » -> $($c[1])" { Lancer-Outil 'carnet-commandes.ps1' @{ Quoi = $c[0] } | Should Match $c[1] }
    }
    # 17/11 : sources en plus (Paramètres ms-settings, aide PowerShell, adb, dépannage Microsoft) ; banc : top 3 20/34 -> 31/34
    $cas2 = @(@("ouvrir les réglages du point d'accès mobile", 'ms-settings:network-mobilehotspot'), @('voir les cartes réseau', 'get-netadapter'),
              @('ouvrir un port dans le pare-feu', 'netfirewallrule'), @("le son ne marche plus par l'hdmi", 'depannage:.*hdmi'),
              @("éteindre l'ordinateur dans une heure", '## shutdown '), @('installer une application apk sur le téléphone', 'adb'),
              @('lancer un programme tous les jours à 8 heures', 'schtasks'))
    foreach ($c in $cas2) {
        It "(sources) « $($c[0]) » -> $($c[1])" { Lancer-Outil 'carnet-commandes.ps1' @{ Quoi = $c[0] } | Should Match $c[1] }
    }
    # 20/11 (idée n°53) : écriture SMS et fautes remises au propre avant la recherche ; banc dur top 3 16/36 -> 31/36
    $cas3 = @(@('c koi mon adress ip', 'ipconfig|get-netipaddress'), @("redemare l'ordi", 'shutdown|restart-computer'),
              @('comment je vire une appli de mon tel', 'adb-uninstall|adb:.*uninstall'), @('eteint le pc ds 1h', '## shutdown '))
    foreach ($c in $cas3) {
        It "(sms, fautes) « $($c[0]) » -> $($c[1])" { Lancer-Outil 'carnet-commandes.ps1' @{ Quoi = $c[0] } | Should Match $c[1] }
    }
    # 20/11 (idée n°55) : vocabulaire du métier ; banc vocabulaire (neuf) top 1 11/30 -> 22/30, top 3 17/30 -> 28/30
    $cas4 = @(@('formater une cle usb', 'format-volume|## format |diskpart'), @("voir l'arborescence dun dossier", '## tree '),
              @('défragmenter le disque dur', 'defrag|optimize-volume'), @('changer le fuseau horaire', 'tzutil|set-timezone'))
    foreach ($c in $cas4) {
        It "(vocabulaire) « $($c[0]) » -> $($c[1])" { Lancer-Outil 'carnet-commandes.ps1' @{ Quoi = $c[0] } | Should Match $c[1] }
    }
    It 'les sources en plus existent (Paramètres, aide PowerShell, adb, dépannage)' {
        foreach ($s in 'parametres', 'aide-powershell', 'adb', 'depannage') {
            (Join-Path (Split-Path $o) "connaissances\carnet-sources\$s.json") | Should Exist
            (Join-Path (Split-Path $o) "connaissances\carnet-sources\$s-sens.json") | Should Exist
        }
    }
    It 'rien trouvé -> renvoie vers Internet (pas une réponse inventée)' { Lancer-Outil 'carnet-commandes.ps1' @{ Quoi = 'zzqx wwkj' } | Should Match 'Internet' }
    It 'hors sujet (recette) -> Internet, pas une commande « proche » par le sens (seuil 0,45)' { Lancer-Outil 'carnet-commandes.ps1' @{ Quoi = 'recette de gâteau au chocolat' } | Should Match '^Rien dans le carnet' }
}
Describe 'fermer-programme : fermer par le nom, vérifié, jamais un programme vital (17/11/2026)' {
    # Essais SEULEMENT sur un programme lancé exprès (ping) : le 17/11, un essai sur « le navigateur » a fermé le Chrome de l'utilisateur.
    $script = Join-Path $env:USERPROFILE '.agents\skills\fermer-programme\fermer.ps1'
    function Lancer-Fermer([string[]]$a) { (& powershell -NoProfile -ExecutionPolicy Bypass -File $script @a 2>&1 | ForEach-Object { "$_" }) -join "`n" }
    . $script
    It 'fautes tolérées : « ferfox » ressemble à firefox, pas « ping » à « pong »' {
        Est-Proche 'ferfox' 'firefox' | Should Be $true
        Est-Proche 'ping' 'pong' | Should Be $false
        Est-Proche 'vlc' 'svchost' | Should Be $false
    }
    It 'un programme ouvert passe devant ceux qui tournent en fond (Edge en fond pas fermé pour « navigateur »)' {
        $t = @{ firefox = @([pscustomobject]@{ MainWindowHandle = 5 }); msedge = @([pscustomobject]@{ MainWindowHandle = 0 }) }
        @((Garder-Visibles $t).Keys) | Should Be @('firefox')
    }
    It 'deux programmes ouverts gardés tous les deux (le script demande alors lequel)' {
        $t = @{ firefox = @([pscustomobject]@{ MainWindowHandle = 5 }); chrome = @([pscustomobject]@{ MainWindowHandle = 7 }) }
        (Garder-Visibles $t).Count | Should Be 2
    }
    It 'ferme le programme demandé et vérifie qu''il ne tourne plus' {
        $p = Start-Process ping -ArgumentList '-n', '60', '127.0.0.1' -WindowStyle Hidden -PassThru
        Start-Sleep -Milliseconds 500
        # d'abord en simulation : si autre chose que ping serait fermé, on s'arrête là (17/11 au soir : ce test a fermé l'Outil Capture d'écran)
        $sim = Lancer-Fermer @('fermer', 'ping', '-Simuler')
        $sim | Should Match 'ping'
        $sim | Should Not Match 'snippingtool'
        Lancer-Fermer @('fermer', 'ping') | Should Match '^FERMÉ : ping'
        Get-Process -Id $p.Id -ErrorAction SilentlyContinue | Should BeNullOrEmpty
    }
    It 'refuse un programme vital (explorer) et ne le ferme pas' {
        Lancer-Fermer @('fermer', 'explorer') | Should Match 'REFUS'
        Get-Process explorer -ErrorAction SilentlyContinue | Should Not BeNullOrEmpty
    }
    It 'rien d''ouvert à ce nom -> le dit (en simulation : le 17/11 « zzqxprogramme » a fermé wpscloudsvr)' { Lancer-Fermer @('fermer', 'zzqxprogramme', '-Simuler') | Should Match '^RIEN À FERMER' }
    It 'un nom de programme n''est pas trouvé DANS un mot plus long de la demande' { Est-Proche 'zzqxprogramme' 'program' | Should Be $false; Est-Proche 'fire' 'firefox' | Should Be $true }
    It 'jamais au MILIEU d''un nom : « ping » n''est pas snippingtool, « note » n''est pas onenote (17/11 au soir)' { Est-Proche 'ping' 'snippingtool' | Should Be $false; Est-Proche 'note' 'onenote' | Should Be $false; Est-Proche 'notep' 'notepad' | Should Be $true }
}
Describe 'site-local : lancer, état, arrêter un site local (17/11/2026, idée n°2)' {
    # sur une page d'essai, port 18793 ; LOCALAPPDATA redirigé (sites.json de test) ; le navigateur ne s'ouvre pas
    $projets = Join-Path $TestDrive 'Projets'; New-Item -ItemType Directory -Force (Join-Path $projets 'mon-blog') | Out-Null
    [IO.File]::WriteAllText((Join-Path $projets 'mon-blog\index.html'), '<html><head><title>Blog essai</title></head><body>ok</body></html>')
    $la = Join-Path $TestDrive 'la'; New-Item -ItemType Directory -Force $la | Out-Null
    function Site([string]$action, [string]$nom) {
        $a = $env:LOCALAPPDATA; $env:LOCALAPPDATA = $la
        try { (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'site-local.ps1') -Action $action -Projet $nom -Port 18793 -SansNavigateur -DossierProjets $projets 2>&1 | ForEach-Object { "$_" }) -join "`n" }
        finally { $env:LOCALAPPDATA = $a }
    }
    It 'nom approché (« mon blog ») -> le bon projet ; lancé, page testée' {
        $s = Site 'lancer' 'mon blog'
        $s | Should Match 'PROJET : mon-blog'; $s | Should Match 'LANCÉ ET VÉRIFIÉ'; $s | Should Match 'TITRE DE LA PAGE : Blog essai'
    }
    It 'état : MARCHE, puis relancer ne relance pas ce qui marche' {
        Site 'etat' 'mon-blog' | Should Match 'ÉTAT : MARCHE'
        Site 'lancer' 'mon-blog' | Should Match 'DÉJÀ EN MARCHE'
    }
    It 'arrêter : le port est libéré, état ARRÊTÉ' {
        Site 'arreter' 'mon-blog' | Should Match 'ARRÊTÉ : python'
        Site 'etat' 'mon-blog' | Should Match 'ÉTAT : ARRÊTÉ'
    }
    It 'projet inconnu -> ÉCHEC avec la liste des projets' { Site 'etat' 'zzz' | Should Match 'introuvable.*mon-blog' }
    It 'jamais le dossier d''oOTA' {
        $a = $env:LOCALAPPDATA; $env:LOCALAPPDATA = $la
        try { (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'site-local.ps1') -Action lancer -Projet (Split-Path $o) -SansNavigateur 2>&1) -join ' ' | Should Match 'REFUSÉ' } finally { $env:LOCALAPPDATA = $a }
    }
    It 'outils.json : site_local appelle le script par position (« lancer oota-v2 »), lecture seule pour « etat »' {
        $s = @((Get-Content (Join-Path (Split-Path $o) 'outils.json') -Raw -Encoding UTF8 | ConvertFrom-Json).outils | Where-Object nom -eq 'site_local')[0]
        ($s.commande -join ' ') | Should Match 'site-local\.ps1 \{action\} \{nom\}$'
        'etat oota-v2' | Should Match $s.lecture_si
        'lancer oota-v2' | Should Not Match $s.lecture_si
    }
}

Describe 'rappels.ps1 : rappels et tâches régulières (idée n°24)' {
    $m = '2026-11-17T18:45:00'   # mardi 17/11/2026, 18 h 45
    $lire = { param($quand) $s = Lancer-Outil 'rappels.ps1' @{ Action = 'analyser'; Quand = $quand; Maintenant = $m }; if ($s -match '^\{') { $s | ConvertFrom-Json } else { $s } }
    It 'dans 20 minutes -> 19 h 05 aujourd''hui' { (& $lire 'dans 20 minutes').lisible | Should Be 'le 17/11/2026 à 19 h 05' }
    It 'contrôle g14 (28/11) : demi-heure, quart d''heure, trois quarts d''heure' {
        (& $lire 'dans une demi heure').lisible | Should Be 'le 17/11/2026 à 19 h 15'
        (& $lire "dans un quart d'heure").lisible | Should Be 'le 17/11/2026 à 19 h 00'
        (& $lire "dans trois quarts d'heure").lisible | Should Be 'le 17/11/2026 à 19 h 30'
    }
    It 'demain à 9h -> 18/11 à 9 h' { (& $lire 'demain à 9h').lisible | Should Be 'le 18/11/2026 à 09 h 00' }
    It 'à 18h30 déjà passé -> demain' { (& $lire 'à 18h30').lisible | Should Be 'le 18/11/2026 à 18 h 30' }
    It 'ce soir -> 20 h aujourd''hui' { (& $lire 'ce soir').lisible | Should Be 'le 17/11/2026 à 20 h 00' }
    It 'lundi à 14h30 -> lundi prochain 23/11' { (& $lire 'lundi à 14h30').lisible | Should Be 'le 23/11/2026 à 14 h 30' }
    It 'à 3h de l''après-midi -> 15 h' { (& $lire "à 3h de l'après-midi").lisible | Should Match '15 h 00' }
    It 'le 25/11 à 10h' { (& $lire 'le 25/11 à 10h').lisible | Should Be 'le 25/11/2026 à 10 h 00' }
    It 'tous les jours à 8h -> chaque jour' { $r = & $lire 'tous les jours à 8h'; $r.repetition | Should Be 'jour'; $r.lisible | Should Be 'tous les jours à 08 h 00' }
    It 'chaque lundi et jeudi à 9h -> ces deux jours seulement' { $r = & $lire 'chaque lundi et jeudi à 9h'; $r.repetition | Should Be 'semaine'; ($r.jours -join ',') | Should Be 'lundi,jeudi' }
    It 'en semaine à 7h -> du lundi au vendredi' { (& $lire 'en semaine à 7h').jours.Count | Should Be 5 }
    It 'toutes les 2 heures -> intervalle de 120 min' { $r = & $lire 'toutes les 2 heures'; $r.repetition | Should Be 'intervalle'; $r.minutes | Should Be 120 }
    It 'expression floue (« bientôt ») -> PAS COMPRIS, jamais une heure inventée' { & $lire 'bientôt' | Should Match 'PAS COMPRIS' }
    It 'toutes les minutes -> refusé (pas plus souvent que 5 min)' { & $lire 'toutes les minutes' | Should Match 'PAS COMPRIS' }
    Context 'créer, lister, sonner, supprimer (fichier et nom de tâche de test)' {
        $env:OOTA_RAPPELS = Join-Path $TestDrive 'rappels.json'; $env:OOTA_RAPPELS_PREFIXE = 'oOTA - essai des tests '; $env:OOTA_RAPPEL_SANS_FENETRE = '1'
        It 'simulation : rien de créé' {
            Lancer-Outil 'rappels.ps1' @{ Action = 'ajouter'; Texte = 'essai'; Quand = 'demain à 9h'; Simuler = $true } | Should Match 'simulation'
            Test-Path $env:OOTA_RAPPELS | Should Be $false
        }
        It 'heure incomprise -> ÉCHEC, rien de créé' { Lancer-Outil 'rappels.ps1' @{ Action = 'ajouter'; Texte = 'essai'; Quand = 'demande' } | Should Match "ÉCHEC, rien n'a été créé" }
        It 'ajouter (par position, comme oOTA) -> tâche planifiée vérifiée' {
            $s = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'rappels.ps1') ajouter 'essai des tests' 'demain à 9h' rappel 2>&1) -join "`n"
            $s | Should Match 'vérifié dans le Planificateur'
            Get-ScheduledTask -TaskName 'oOTA - essai des tests 1' -ErrorAction SilentlyContinue | Should Not BeNullOrEmpty
        }
        It 'liste' { Lancer-Outil 'rappels.ps1' @{ Action = 'liste' } | Should Match '\[1\] rappel : « essai des tests »' }
        It 'sonner un rappel unique -> message, puis rappel et tâche effacés' {
            Lancer-Outil 'rappels.ps1' @{ Action = 'sonner'; Id = '1' } | Should Match 'FENÊTRE : Rappel : essai des tests'
            Get-ScheduledTask -TaskName 'oOTA - essai des tests 1' -ErrorAction SilentlyContinue | Should BeNullOrEmpty
            Lancer-Outil 'rappels.ps1' @{ Action = 'liste' } | Should Match 'Aucun rappel'
        }
        It 'supprimer par son numéro (par position) -> tâche enlevée' {
            & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'rappels.ps1') ajouter 'second essai' 'tous les lundis à 8h' 2>&1 | Out-Null
            $s = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'rappels.ps1') supprimer 1 2>&1) -join "`n"
            $s | Should Match 'Supprimé'
            Get-ScheduledTask -TaskName 'oOTA - essai des tests 1' -ErrorAction SilentlyContinue | Should BeNullOrEmpty
        }
        It 'supprimer par ses mots (29/11) : « celui pour appeler le proprio » enlève le bon, pas le dernier créé' {
            $f = Join-Path $o 'rappels.ps1'
            & powershell -NoProfile -ExecutionPolicy Bypass -File $f ajouter 'appeler le propriétaire' 'demain à 10h' 2>&1 | Out-Null
            & powershell -NoProfile -ExecutionPolicy Bypass -File $f ajouter 'sortir le linge' 'demain à 18h' 2>&1 | Out-Null
            $s = (& powershell -NoProfile -ExecutionPolicy Bypass -File $f supprimer 'celui pour appeler le proprio' 2>&1) -join "`n"
            $s | Should Match 'Supprimé.*propriétaire'
            $l = Lancer-Outil 'rappels.ps1' @{ Action = 'liste' }
            $l | Should Match 'sortir le linge'; $l | Should Not Match 'propriétaire'
            (& powershell -NoProfile -ExecutionPolicy Bypass -File $f supprimer 'le dentiste' 2>&1) -join "`n" | Should Match "ÉCHEC : aucun rappel ne parle"
            (& powershell -NoProfile -ExecutionPolicy Bypass -File $f supprimer 'linge' 2>&1) -join "`n" | Should Match 'Supprimé.*linge'
        }
        Get-ScheduledTask -TaskName 'oOTA - essai des tests *' -ErrorAction SilentlyContinue | Unregister-ScheduledTask -Confirm:$false
        Remove-Item Env:\OOTA_RAPPELS, Env:\OOTA_RAPPELS_PREFIXE, Env:\OOTA_RAPPEL_SANS_FENETRE -ErrorAction SilentlyContinue
    }
}

Describe 'Tableau de bord : page de discussion avec oOTA (idée n°25)' {
    $port = 18771
    $p = Start-Process powershell -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path (Split-Path $ici) 'tableau-de-bord\serveur.ps1')`" -Port $port" -WindowStyle Hidden -PassThru
    $b = "http://localhost:$port"
    for ($i = 0; $i -lt 30; $i++) { try { Invoke-WebRequest "$b/ping" -UseBasicParsing -TimeoutSec 2 | Out-Null; break } catch { Start-Sleep -Milliseconds 300 } }
    It 'la page de discussion s''affiche' { (Invoke-WebRequest "$b/discussion" -UseBasicParsing).Content | Should Match 'oOTA · discussion' }
    It 'envoyer sans l''en-tête spécial -> 403 (une page web ne peut pas faire agir oOTA)' {
        $code = try { Invoke-WebRequest "$b/demande" -Method Post -Body '{"texte":"x"}' -UseBasicParsing | Out-Null; 200 } catch { $_.Exception.Response.StatusCode.value__ }
        $code | Should Be 403
    }
    It 'en GET -> 403' { $code = try { Invoke-WebRequest "$b/demande" -UseBasicParsing -Headers @{ 'X-oOTA' = 'discussion' } | Out-Null; 200 } catch { $_.Exception.Response.StatusCode.value__ }; $code | Should Be 403 }
    It 'message vide -> refusé, rien lancé' {
        $code = try { Invoke-WebRequest "$b/demande" -Method Post -Headers @{ 'X-oOTA' = 'discussion' } -Body '{"texte":"  "}' -UseBasicParsing | Out-Null; 200 } catch { $_.Exception.Response.StatusCode.value__ }
        $code | Should Be 409
    }
    It '/suivi répond sans travail en cours' { (Invoke-RestMethod "$b/suivi").travail | Should BeNullOrEmpty }
    # 20/11/2026 : icônes dans le style du logo (image\icones) au lieu des émojis
    It 'chaque icône utilisée par les pages est servie' {
        $pages = (Get-Content (Join-Path (Split-Path $ici) 'tableau-de-bord\page.html') -Raw -Encoding UTF8) + (Get-Content (Join-Path (Split-Path $ici) 'tableau-de-bord\discussion.html') -Raw -Encoding UTF8)
        $noms = @([regex]::Matches($pages, "/icones/([a-z-]+)\.svg") | ForEach-Object { $_.Groups[1].Value }) + @([regex]::Matches($pages, "\['([a-z-]+)'\]|, '([a-z-]+)'\]") | ForEach-Object { ($_.Groups[1].Value + $_.Groups[2].Value) }) | Sort-Object -Unique
        $noms.Count | Should BeGreaterThan 8
        foreach ($n in $noms) { (Invoke-WebRequest "$b/icones/$n.svg" -UseBasicParsing).Headers['Content-Type'] | Should Be 'image/svg+xml' }
    }
    It 'une icône inconnue ou un nom bizarre -> 404' {
        foreach ($u in '/icones/inconnue.svg', '/icones/..%5Cpage.svg', '/icones/RAM.svg') { $code = try { Invoke-WebRequest "$b$u" -UseBasicParsing | Out-Null; 200 } catch { $_.Exception.Response.StatusCode.value__ }; $code | Should Be 404 }
    }
    It 'plus d''émoji dans les pages (les icônes viennent de image\icones)' {
        foreach ($f in 'page.html', 'discussion.html') {
            $h = (Get-Content (Join-Path (Split-Path $ici) "tableau-de-bord\$f") -Raw -Encoding UTF8) -replace 'const ICONES = .*' -replace '\.filter\(l => /\^.*'   # (la table de conversion et le filtre des lignes de la console gardent leurs émojis)
            $h | Should Not Match '[☀-➿]|[\uD83C-\uD83E][\uDC00-\uDFFF]'
        }
    }
    Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
}
# 20/11/2026 : test de seance-surveillee.ps1 archivé avec le script (sauvegardes\rangement-20261120\tests\)

# Idée n°57 (21/11/2026) : nettoyer le PC. Les vrais dossiers (TEMP, caches) ne sont jamais touchés par les tests : -RacineTest.
Describe 'nettoyer-pc.ps1 : supprime seulement les vieux fichiers temporaires, jamais à travers une jonction' {
    $b = Join-Path $TestDrive 'temp-essai'; $cible = Join-Path $TestDrive 'precieux'
    New-Item -ItemType Directory -Force (Join-Path $b 'sous'), (Join-Path $cible 'vide') | Out-Null
    'a' | Set-Content (Join-Path $b 'vieux.tmp'); 'b' | Set-Content (Join-Path $b 'sous\vieux2.tmp'); 'c' | Set-Content (Join-Path $b 'recent.tmp'); 'd' | Set-Content (Join-Path $cible 'document.txt')
    foreach ($f in (Join-Path $b 'vieux.tmp'), (Join-Path $b 'sous\vieux2.tmp'), (Join-Path $cible 'document.txt')) { (Get-Item $f).LastWriteTime = (Get-Date).AddDays(-3) }
    cmd /c mklink /J "$b\lien" "$cible" | Out-Null
    It 'mesurer : compte sans rien supprimer' {
        $s = Lancer-Outil 'nettoyer-pc.ps1' @{ Action = 'mesurer'; RacineTest = $b }
        $s | Should Match 'SIMULATION'
        $s | Should Match '\(2 fichiers\)'
        Test-Path (Join-Path $b 'vieux.tmp') | Should Be $true
    }
    It 'nettoyer : vieux fichiers et dossier vidé supprimés, récent gardé, rien derrière la jonction' {
        $s = Lancer-Outil 'nettoyer-pc.ps1' @{ Action = 'nettoyer'; RacineTest = $b }
        $s | Should Match '2 fichiers supprimés'
        $s | Should Match '^(?s).*(FAIT|RIEN À LIBÉRER) :'
        Test-Path (Join-Path $b 'vieux.tmp') | Should Be $false
        Test-Path (Join-Path $b 'sous') | Should Be $false
        Test-Path (Join-Path $b 'recent.tmp') | Should Be $true
        Test-Path (Join-Path $cible 'document.txt') | Should Be $true
        Test-Path (Join-Path $cible 'vide') | Should Be $true
    }
    It 'action inconnue refusée' { Lancer-Outil 'nettoyer-pc.ps1' @{ Action = 'formater' } | Should Match 'ERREUR' }
    cmd /c rmdir "$b\lien" | Out-Null
}

# Idée n°59 (21/11/2026) : un vrai document Word / PDF, relu avant de dire « FAIT »
Describe 'ecrire-document.ps1 : Word sans Word, PDF par Edge, fichier relu' {
    $src = Join-Path $TestDrive 'lettre.md'; $dos = Join-Path $TestDrive 'docs'
    [IO.File]::WriteAllText($src, "# Lettre de motivation`nMadame, Monsieur,`nJe postule au poste de **technicien**.`n- Rigueur & sérieux`n- Contact <clients>`nCordialement", (New-Object Text.UTF8Encoding $false))
    It 'docx : zip valide, texte et accents retrouvés, gras et puces' {
        $s = Lancer-Outil 'ecrire-document.ps1' @{ Fichier = $src; Format = 'docx'; Dossier = $dos; SansOuvrir = $true }
        $s | Should Match 'FAIT : document Word créé et vérifié'
        $f = @(Get-ChildItem $dos -Filter '*.docx')[0].FullName
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $z = [IO.Compression.ZipFile]::OpenRead($f)
        try { $r = New-Object IO.StreamReader($z.GetEntry('word/document.xml').Open()); $x = $r.ReadToEnd(); $r.Close() } finally { $z.Dispose() }
        $x | Should Match 'Rigueur &amp; sérieux'
        $x | Should Match 'Contact &lt;clients&gt;'
        $x | Should Match '<w:b/></w:rPr><w:t xml:space="preserve">technicien'
        $x | Should Match '• '
    }
    It 'pdf : vrai PDF (commence par %PDF-)' {
        $s = Lancer-Outil 'ecrire-document.ps1' @{ Fichier = $src; Format = 'pdf'; Dossier = $dos; SansOuvrir = $true }
        $s | Should Match 'FAIT : document PDF créé et vérifié'
        $f = @(Get-ChildItem $dos -Filter '*.pdf')[0].FullName
        [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($f), 0, 5) | Should Be '%PDF-'
    }
    It 'texte vide ou absent : ÉCHEC, jamais FAIT' {
        $vide = Join-Path $TestDrive 'vide.md'; [IO.File]::WriteAllText($vide, '   ')
        Lancer-Outil 'ecrire-document.ps1' @{ Fichier = $vide; Format = 'docx'; Dossier = $dos; SansOuvrir = $true } | Should Match '^ÉCHEC'
        Lancer-Outil 'ecrire-document.ps1' @{ Fichier = (Join-Path $TestDrive 'absent.md'); Format = 'docx'; Dossier = $dos; SansOuvrir = $true } | Should Match '^ÉCHEC'
    }
}

# Idée n°64 (21/11/2026) : lire un document pour le résumer (le texte vient du fichier, avec les pages)
Describe 'lire-document.py : PDF avec pages, Word, HTML, fichier absent' {
    $src = Join-Path $TestDrive 'r.md'; $dos = Join-Path $TestDrive 'lus'
    [IO.File]::WriteAllText($src, "# Rapport annuel`nLe chiffre est de 42 euros.`n- point & suite", (New-Object Text.UTF8Encoding $false))
    Lancer-Outil 'ecrire-document.ps1' @{ Fichier = $src; Format = 'docx'; Dossier = $dos; SansOuvrir = $true } | Out-Null
    Lancer-Outil 'ecrire-document.ps1' @{ Fichier = $src; Format = 'pdf'; Dossier = $dos; SansOuvrir = $true } | Out-Null
    $lire = { param($f) $env:PYTHONIOENCODING = 'utf-8'; (& $python -E -P (Join-Path $o 'lire-document.py') $f 2>&1 | ForEach-Object { "$_" }) -join "`n" }
    It 'docx : texte et nombre de mots' {
        $s = & $lire @(Get-ChildItem $dos -Filter '*.docx')[0].FullName
        $s | Should Match '^DOCUMENT : .*\.docx \(\d+ mots\)'
        $s | Should Match 'chiffre est de 42 euros'
        $s | Should Match 'point & suite'
    }
    It 'pdf : repère de page pour citer la source' {
        $s = & $lire @(Get-ChildItem $dos -Filter '*.pdf')[0].FullName
        $s | Should Match '^DOCUMENT : .*\(1 pages'
        $s | Should Match '\[page 1\]'
        $s | Should Match '42 euros'
    }
    It 'html : sans balises ni script' {
        $h = Join-Path $TestDrive 'p.html'; [IO.File]::WriteAllText($h, '<html><body><h1>Titre</h1><p>Un &amp; deux</p><script>var x=1</script></body></html>')
        $s = & $lire $h
        $s | Should Match 'Un & deux'; $s | Should Not Match 'var x'
    }
    It 'absent ou format inconnu : ÉCHEC' {
        & $lire (Join-Path $TestDrive 'absent.pdf') | Should Match '^ÉCHEC'
        $x = Join-Path $TestDrive 'a.xyz'; 'a' | Set-Content $x; & $lire $x | Should Match '^ÉCHEC'
    }
}

# Idée n°67 (21/11/2026) : mises à jour (le tableau de winget est lu par position des colonnes, jamais deviné)
Describe 'mises-a-jour.ps1 : lecture du tableau de winget, actions' {
    It 'action inconnue ou sans logiciel : ERREUR, rien lancé' {
        Lancer-Outil 'mises-a-jour.ps1' @{ Action = 'formater' } | Should Match 'ERREUR'
        Lancer-Outil 'mises-a-jour.ps1' @{ Action = 'mettre-a-jour' } | Should Match 'ERREUR'
    }
    It 'le tableau français de winget donne nom, id, versions' {
        $code = [IO.File]::ReadAllText((Join-Path $o 'mises-a-jour.ps1'))
        $fn = [regex]::Match($code, '(?s)function Lire-Tableau.*?\n}\r?\n').Value
        . ([scriptblock]::Create($fn))
        $t = @('Nom                     ID                   Version   Disponible Source', '----------------------------------------------------------------------',
               'Notepad++ (64-bit x64)  Notepad++.Notepad++  8.9.4     8.9.9.1    winget', 'Zoom Workplace          Zoom.Zoom.EXE        7.1.9 (48550) 7.2.5 (51704) winget', '2 mises à niveau disponibles.')
        $r = @(Lire-Tableau $t)
        $r.Count | Should Be 2
        $r[0].id | Should Be 'Notepad++.Notepad++'; $r[0].version | Should Be '8.9.4'; $r[0].disponible | Should Be '8.9.9.1'
    }
}

# Idée n°63 (21/11/2026) : convertir un fichier ; l'original n'est jamais remplacé, le résultat est rouvert
Describe 'convertir-fichier.py : Word -> PDF, image, fusion, découpe, jamais écraser' {
    $dos = Join-Path $TestDrive 'conv'; New-Item -ItemType Directory -Force $dos | Out-Null
    $src = Join-Path $TestDrive 'c.md'; [IO.File]::WriteAllText($src, "# Bilan de l'année`nTotal : **1 234 euros**.`n- été & hiver", (New-Object Text.UTF8Encoding $false))
    Lancer-Outil 'ecrire-document.ps1' @{ Fichier = $src; Format = 'docx'; Dossier = $dos; SansOuvrir = $true } | Out-Null
    $conv = { $env:PYTHONIOENCODING = 'utf-8'; (& $python -E -P (Join-Path $o 'convertir-fichier.py') @args 2>&1 | ForEach-Object { "$_" }) -join "`n" }
    $docx = @(Get-ChildItem $dos -Filter '*.docx')[0].FullName
    It 'docx -> PDF : texte retrouvé dans le PDF, original intact, 2e conversion = nouveau nom' {
        $s = & $conv pdf $docx
        $s | Should Match '^FAIT : PDF créé et vérifié : .+\.pdf \(1 page'
        & $conv pdf $docx | Should Match '\(2\)\.pdf'
        Test-Path $docx | Should Be $true
    }
    It 'image : format et taille (50 %, largeur seule quand le format est vide)' {
        & $python -c "from PIL import Image; Image.new('RGBA',(400,300),(10,20,30,128)).save(r'$dos\p.png')"
        & $conv image "$dos\p.png" jpg 50% | Should Match 'JPEG, 200 x 150 pixels'
        & $conv image "$dos\p.png" 100 | Should Match 'PNG, 100 x 75 pixels'
    }
    It 'fusionner puis découper : pages comptées, page inexistante refusée' {
        $pdf = @(Get-ChildItem $dos -Filter '*.pdf')[0].FullName
        $s = & $conv fusionner "$pdf;$dos\p.png"; $s | Should Match '\(2 pages'
        $f = @(Get-ChildItem $dos -Filter '*fusionné*.pdf')[0].FullName
        & $conv decouper $f 2 | Should Match 'FAIT : PDF créé et vérifié : .+\(1 page : 2, sur 2\)'
        & $conv decouper $f 9 | Should Match "ÉCHEC : le PDF n'a que 2 page"
    }
    It 'fichier introuvable, action inconnue : ÉCHEC' {
        & $conv pdf (Join-Path $dos 'absent.docx') | Should Match '^ÉCHEC'
        & $conv formater $docx | Should Match '^ÉCHEC : action inconnue'
    }
}

# Idée n°62 (21/11/2026) : fichiers en masse ; plan d'abord, puis exactement ce plan, rien d'écrasé, annulation
Describe 'fichiers-en-masse.ps1 : plan, faire, annuler, zip' {
    $d = Join-Path $TestDrive 'masse'; New-Item -ItemType Directory -Force $d | Out-Null
    $env:OOTA_MASSE_ETAT = Join-Path $TestDrive 'masse-etat'
    1..3 | ForEach-Object { "x$_" | Set-Content "$d\IMG_00$_.jpg"; (Get-Item "$d\IMG_00$_.jpg").LastWriteTime = (Get-Date).AddDays(-$_) }
    'deja' | Set-Content "$d\Vacances - 001.jpg"; 'f' | Set-Content "$d\facture.pdf"
    $m = { (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'fichiers-en-masse.ps1') @args 2>&1 | ForEach-Object { "$_" }) -join "`n" }
    It 'faire sans plan : refusé, rien ne bouge' { & $m faire renommer "source=$d" | Should Match "^ÉCHEC : il n'y a pas de plan"; Test-Path "$d\IMG_001.jpg" | Should Be $true }
    It 'plan : rien ne bouge, le nom déjà pris par un fichier du lot reste utilisable' {
        $s = & $m plan renommer "source=$d" filtre=photos "cible=Vacances"
        $s | Should Match "PLAN \(rien n'a été fait\) : renommer 4"
        $s | Should Match 'IMG_003\.jpg -> Vacances - 001\.jpg'
        Test-Path "$d\IMG_003.jpg" | Should Be $true
    }
    It 'faire : 4 renommés et vérifiés, aucun contenu perdu ; annuler remet tout' {
        & $m faire renommer "source=$d" | Should Match 'FAIT : 4 fichier\(s\) renommé\(s\), vérifié'
        (Get-Content "$d\Vacances - 004.jpg") | Should Be 'deja'
        & $m annuler | Should Match 'FAIT : annulation vérifiée : 4'
        (Get-Content "$d\Vacances - 001.jpg") | Should Be 'deja'; (Get-Content "$d\IMG_003.jpg") | Should Be 'x3'
    }
    It 'n°214 : « remplacer:2026-11-22 = » (sans >) enlève le morceau, sans espace en trop' {
        $d2 = Join-Path $TestDrive 'masse2'; New-Item -ItemType Directory -Force $d2 | Out-Null; 'a' | Set-Content "$d2\2026-11-22 note 1.txt"
        & $m plan renommer "source=$d2" filtre=txt "cible=remplacer:2026-11-22 =" | Should Match '2026-11-22 note 1\.txt -> note 1\.txt'
        & $m plan renommer "source=$d2" filtre=txt "cible=renommer:remplacer:2026-11-22 =" | Should Match '2026-11-22 note 1\.txt -> note 1\.txt'   # n°215
    }
    It 'déplacer : nouveau dossier créé, fichier déplacé et vérifié' {
        & $m plan deplacer "source=$d" filtre=pdf "cible=Factures" | Should Match 'nouveau dossier'
        & $m faire deplacer "source=$d" | Should Match 'FAIT : 1 fichier\(s\) déplacé'
        Test-Path "$d\Factures\facture.pdf" | Should Be $true
    }
    It 'zip puis dézip : nouveaux fichiers, rien d''écrasé' {
        & $m faire compresser "source=$d" filtre=photos "cible=$TestDrive\photos.zip" | Should Match 'FAIT : zip créé et vérifié : .+ \(4 fichiers'
        & $m faire decompresser "source=$TestDrive\photos.zip" | Should Match 'FAIT : zip décompressé et vérifié : 4'
        & $m faire decompresser "source=$TestDrive\photos.zip" | Should Match 'photos \(2\)'
    }
    It 'dossier de Windows refusé' { & $m plan renommer 'source=C:\Windows' cible=x | Should Match '^REFUS' }
    Remove-Item Env:\OOTA_MASSE_ETAT
}

# Idée n°66 (21/11/2026) : imprimante ; l'impression vers « Microsoft Print to PDF » prouve tout le chemin sans papier
Describe 'imprimante.ps1 : état, impression vérifiée, erreurs' {
    $imp = { (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'imprimante.ps1') @args 2>&1 | ForEach-Object { "$_" }) -join "`n" }
    It 'etat : service et imprimantes listés, vraies / virtuelles distinguées' { $s = & $imp etat; $s | Should Match "Service d'impression"; $s | Should Match 'virtuelle|vraie imprimante|AUCUNE IMPRIMANTE' }
    It 'imprimer en PDF : le fichier imprimé est relu (pages)' -Skip:(-not (Get-Printer -Name 'Microsoft Print to PDF' -ErrorAction SilentlyContinue)) {
        $src = Join-Path $TestDrive 'a-imprimer.md'; [IO.File]::WriteAllText($src, "# Essai`nUne ligne.", (New-Object Text.UTF8Encoding $false))
        $sortie = Join-Path $TestDrive 'imprime.pdf'
        & $imp imprimer "fichier=$src" imprimante=pdf "sortiepdf=$sortie" | Should Match '^ENVOYÉ : 1 page'
        Test-Path $sortie | Should Be $true
    }
    It 'imprimante inconnue ou fichier absent : ÉCHEC, rien envoyé' {
        & $imp imprimer "fichier=$TestDrive\absent.pdf" | Should Match 'ÉCHEC'
        & $imp imprimer "fichier=x.pdf" imprimante=nexistepas | Should Match '^ÉCHEC : imprimante'
    }
}

# Idée n°60 (21/11/2026) : sauvegarde ; plan, copie, 2e passe qui ne trouve plus rien, fichier ouvert signalé
Describe 'sauvegarder.ps1 : plan, copie vérifiée, rien supprimé à destination' {
    $t = Join-Path $TestDrive 'sauve'; New-Item -ItemType Directory -Force "$t\Docs\sous", "$t\Dest" | Out-Null
    'a' | Set-Content "$t\Docs\a.txt"; 'b' | Set-Content "$t\Docs\sous\b été.txt"; 'vieux' | Set-Content "$t\Dest\garde-moi.txt"
    $sv = { (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'sauvegarder.ps1') @args 2>&1 | ForEach-Object { "$_" }) -join "`n" }
    It 'plan : compte sans rien copier' { $s = & $sv plan "sources=$t\Docs" "vers=$t\Dest"; $s | Should Match '2 fichier\(s\) à copier'; Test-Path "$t\Dest\Docs" | Should Be $false }
    It 'sauvegarder : FAIT seulement si la 2e passe ne trouve plus rien ; rien supprimé à destination' {
        & $sv sauvegarder "sources=$t\Docs" "vers=$t\Dest" | Should Match 'FAIT : sauvegarde vérifiée .+ 2 fichier\(s\) copié'
        Test-Path "$t\Dest\Docs\sous\b été.txt" | Should Be $true; Test-Path "$t\Dest\garde-moi.txt" | Should Be $true
    }
    It 'fichier ouvert par un programme : ÉCHEC PARTIEL qui le nomme' {
        $fs = [IO.File]::Open("$t\Docs\verrou.txt", 'Create', 'ReadWrite', 'None')
        try { $s = & $sv sauvegarder "sources=$t\Docs" "vers=$t\Dest" } finally { $fs.Close() }
        $s | Should Match 'ÉCHEC PARTIEL'; $s | Should Match 'verrou\.txt'
    }
}

# Idées n°61 et n°65 (21/11/2026) : diagnostic Windows (lecture seule) et explication d'erreur par les faits
Describe 'reparer-windows.ps1 et expliquer-erreur.ps1 : faits mesurés, rien modifié' {
    It 'diagnostic : les 4 parties et une proposition (ou RIEN À RÉPARER)' {
        $s = Lancer-Outil 'reparer-windows.ps1' @{ Action = 'diagnostic' }
        foreach ($p in 'Services importants', 'Réseau', 'Erreurs graves', 'Ce que je propose') { $s | Should Match $p }
    }
    It 'action inconnue, service introuvable : rien lancé' {
        Lancer-Outil 'reparer-windows.ps1' @{ Action = 'formater' } | Should Match '^ERREUR'
        Lancer-Outil 'reparer-windows.ps1' @{ Action = 'relancer-service'; Nom = 'nexistepas123' } | Should Match 'introuvable'
    }
    It 'code décodé par Windows (nom + phrase française), piste connue' {
        $s = Lancer-Outil 'expliquer-erreur.ps1' @{ Texte = 'Erreur 0x80070005 au démarrage' }
        $s | Should Match 'ERROR_ACCESS_DENIED = « Accès refusé'
        $s | Should Match 'PISTES'
    }
    It 'dll manquante -> action d''oOTA proposée ; code inconnu signalé' {
        Lancer-Outil 'expliquer-erreur.ps1' @{ Texte = 'MSVCP140.dll est introuvable' } | Should Match 'dis-moi « installe Microsoft Visual C\+\+'
        Lancer-Outil 'expliquer-erreur.ps1' @{ Texte = 'erreur 0x800f0922' } | Should Match "pas de description pour ce code"
    }
    It 'le .exe nommé par l''erreur est identifié sur le PC, ou dit inconnu (08/12 : GXT177.exe, logiciel de souris)' {
        Lancer-Outil 'expliquer-erreur.ps1' @{ Texte = "Access violation in module 'explorer.exe'" } | Should Match 'PROGRAMME \(identifié sur ce PC\) : explorer\.exe'
        Lancer-Outil 'expliquer-erreur.ps1' @{ Texte = 'zzqx987.exe a cessé de fonctionner' } | Should Match 'zzqx987\.exe : aucun programme'
    }
    It 'capture : le texte est lu par la reconnaissance de Windows' {
        $img = Join-Path $TestDrive 'err.png'
        & $python -c "from PIL import Image, ImageDraw, ImageFont; im=Image.new('RGB',(700,90),'white'); ImageDraw.Draw(im).text((15,25),'Erreur 0x80070005 : Accès refusé.',fill='black',font=ImageFont.truetype('segoeui.ttf',28)); im.save(r'$img')"
        Lancer-Outil 'expliquer-erreur.ps1' @{ Image = $img } | Should Match 'ERROR_ACCESS_DENIED'
    }
}

# 21/11/2026 : un fichier d'essai du dossier temporaire avait été retenu « pour toujours » dans le carnet des lieux
Describe 'localiser.ps1 : ce qui est DANS le dossier temporaire n''est pas retenu' {
    It 'chemin sous %TEMP% : pas retenu ; dossier ailleurs : retenu' {
        $env:OOTA_CARNET = Join-Path $TestDrive 'lieux.json'
        try {
            $tmpF = Join-Path $env:TEMP "oota-essai-lieu-$PID.txt"; 'x' | Set-Content $tmpF
            $s = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'localiser.ps1') -Apprendre "convertis $tmpF en PDF" 2>&1 | Out-String)
            $s | Should Not Match 'RETENU'
            (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'localiser.ps1') -Apprendre "le dossier C:\Windows\System32\drivers" 2>&1 | Out-String) | Should Match 'RETENU'
        } finally { Remove-Item $tmpF -ErrorAction SilentlyContinue; Remove-Item Env:\OOTA_CARNET }
    }
}

# 22/11/2026 (test en vrai) : « ya quoi comme dossiers dans mon ancien pc ? » : aucun outil ne listait des dossiers (Goose, 5 min)
Describe 'mesurer-fichiers.ps1 -Operation dossiers : les sous-dossiers directs, comptés par le programme' {
    It '2 sous-dossiers et 1 fichier' {
        $r = Join-Path $TestDrive 'racine'; New-Item -ItemType Directory -Force "$r\alpha", "$r\beta" | Out-Null; 'x' | Set-Content "$r\a.txt"; 'y' | Set-Content "$r\alpha\b.txt"
        $s = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'mesurer-fichiers.ps1') -Dossier $r -Filtre tout -Operation dossiers -SousDossiers non 2>&1 | Out-String)
        $s | Should Match 'RÉSULTAT : 2 sous-dossier\(s\) et 1 fichier\(s\)'
        $s | Should Match '- alpha  \(1 élément'
    }
}
Describe 'localiser.ps1 : un lieu trop général ne s''apprend pas tout seul (22/11)' {
    It 'chercher le nom du dossier utilisateur ne le retient pas dans le carnet' {
        $env:OOTA_CARNET = Join-Path $TestDrive 'lieux-general.json'
        try { & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'localiser.ps1') -Quoi (Split-Path $env:USERPROFILE -Leaf) 2>&1 | Out-Null
              $t = if (Test-Path $env:OOTA_CARNET) { [IO.File]::ReadAllText($env:OOTA_CARNET) } else { '' } } finally { Remove-Item Env:\OOTA_CARNET }
        $t | Should Not Match ('"chemin":\s*"' + [regex]::Escape(($env:USERPROFILE -replace '\\', '\\')) + '"')
    }
}
Describe 'localiser.ps1 : à note égale, le dossier parent passe devant son sous-dossier' {
    It '« mon ancien pc » -> le dossier de l''ancien PC, pas un sous-dossier qui reprend ces mots' {
        $env:OOTA_CARNET = Join-Path $TestDrive 'lieux-parent.json'
        $p = Join-Path $TestDrive 'Vieux PC'; New-Item -ItemType Directory -Force "$p\code" | Out-Null
        $carnet = [ordered]@{ lieux = @([ordered]@{ nom = 'ancien PC zorglub'; chemin = $p; type = 'dossier'; mots = @('ancien', 'zorglub') },
                                       [ordered]@{ nom = 'code de ancien PC zorglub'; chemin = "$p\code"; type = 'dossier'; mots = @('ancien', 'zorglub'); proprietaire = 'utilisateur' }) }
        [IO.File]::WriteAllText($env:OOTA_CARNET, ($carnet | ConvertTo-Json -Depth 5), (New-Object Text.UTF8Encoding $true))
        try { $s = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'localiser.ps1') -Quoi 'mon ancien pc zorglub' -SansRetenir -Rapide 2>&1 | Out-String) } finally { Remove-Item Env:\OOTA_CARNET }
        $s | Should Match ([regex]::Escape("MEILLEUR RÉSULTAT : $p ") )
    }
    It '« le dossier zorglub » -> le dossier au nom exact, au-dessus d''un lieu du carnet « code de zorglub » (22/11)' {
        $env:OOTA_CARNET = Join-Path $TestDrive 'lieux-nom-exact.json'
        $p = Join-Path $TestDrive 'zorglub'; New-Item -ItemType Directory -Force "$p\code" | Out-Null
        $carnet = [ordered]@{ lieux = @([ordered]@{ nom = 'code de zorglub'; chemin = "$p\code"; type = 'dossier'; mots = @('code', 'zorglub') }) }
        [IO.File]::WriteAllText($env:OOTA_CARNET, ($carnet | ConvertTo-Json -Depth 5), (New-Object Text.UTF8Encoding $true))
        try {
            $s1 = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'localiser.ps1') -Quoi 'le dossier zorglub' -SansRetenir -Rapide 2>&1 | Out-String)
            $s2 = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'localiser.ps1') -Quoi 'code de zorglub' -SansRetenir -Rapide 2>&1 | Out-String)
        } finally { Remove-Item Env:\OOTA_CARNET }
        $s1 | Should Match ([regex]::Escape("MEILLEUR RÉSULTAT : $p "))
        $s2 | Should Match ([regex]::Escape("MEILLEUR RÉSULTAT : $p\code "))
    }
}

Describe 'localiser.ps1 : mots équivalents et nom exact (contrôle de généralisation g19, 28/11)' {
    It '« mon vieux zorgpc » trouve le lieu connu comme « ancien zorgpc » ; un FICHIER au nom exact ne passe pas devant un dossier' {
        $env:OOTA_CARNET = Join-Path $TestDrive 'lieux-equiv.json'
        $vieux = Join-Path $TestDrive 'Old zorgpc'; New-Item -ItemType Directory -Force $vieux | Out-Null
        $fich = Join-Path $TestDrive 'zorgphoto.gif'; Set-Content $fich 'x'; $dos = Join-Path $TestDrive 'mes zorgphoto'; New-Item -ItemType Directory -Force $dos | Out-Null
        $carnet = [ordered]@{ lieux = @([ordered]@{ nom = 'ancien zorgpc'; chemin = $vieux; type = 'dossier'; mots = @('ancien', 'zorgpc') },
                                       [ordered]@{ nom = 'zorgphoto.gif'; chemin = $fich; type = 'fichier'; mots = @('zorgphoto') },
                                       [ordered]@{ nom = 'mes zorgphoto'; chemin = $dos; type = 'dossier'; mots = @('zorgphoto') }) }
        [IO.File]::WriteAllText($env:OOTA_CARNET, ($carnet | ConvertTo-Json -Depth 5), (New-Object Text.UTF8Encoding $true))
        try {
            $s1 = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'localiser.ps1') -Quoi 'mon vieux zorgpc' -SansRetenir -Rapide 2>&1 | Out-String)
            $s2 = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'localiser.ps1') -Quoi 'mes zorgphoto' -SansRetenir -Rapide 2>&1 | Out-String)
        } finally { Remove-Item Env:\OOTA_CARNET }
        $s1 | Should Match ([regex]::Escape("MEILLEUR RÉSULTAT : $vieux "))
        $s2 | Should Match ([regex]::Escape("MEILLEUR RÉSULTAT : $dos "))
    }
}

Describe 'localiser.ps1 : un nom écrit tel quel (lettres doublées, tirets) et un dossier tout neuf (28/11 soir, plan fiabilité)' {
    It '« dossier essai-zorgoota sur mon bureau » -> ce dossier, pas un fichier qui contient seulement « zorgoota »' {
        $env:OOTA_CARNET = Join-Path $TestDrive 'lieux-tiret.json'
        $bur = Join-Path $TestDrive 'Bureau-essai'; $vrai = Join-Path $bur 'essai-zorgoota'
        New-Item -ItemType Directory -Force $vrai | Out-Null; Set-Content (Join-Path $bur 'zorgoota_jeu_serpent.html') 'x'
        $env:OOTA_LIEUX_PROCHES = $bur
        try { $s = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'localiser.ps1') -Quoi 'dossier essai-zorgoota sur mon bureau' -SansRetenir 2>&1 | Out-String) }
        finally { Remove-Item Env:\OOTA_CARNET, Env:\OOTA_LIEUX_PROCHES }
        $s | Should Match ([regex]::Escape("MEILLEUR RÉSULTAT : $vrai "))
    }
}

Describe 'localiser.ps1 : un mot APPRIS ne passe pas devant le vrai nom, et une erreur apprise se désapprend (refonte H, 28/11)' {
    It '« dossier zorgheretic » -> le dossier qui s''appelle zorgheretic, pas le projet qui avait appris ce mot ; puis le mot est retiré du projet' {
        $env:OOTA_CARNET = Join-Path $TestDrive 'lieux-appris.json'
        $proj = Join-Path $TestDrive 'Projet Zorg'; $vrai = Join-Path $TestDrive 'zorgheretic'; New-Item -ItemType Directory -Force $proj, $vrai | Out-Null
        $carnet = [ordered]@{ lieux = @([ordered]@{ nom = 'projet zorg'; chemin = $proj; type = 'dossier'; mots = @('projet', 'zorg', 'zorgheretic') },
                                       [ordered]@{ nom = 'zorgheretic'; chemin = $vrai; type = 'dossier'; mots = @('zorgheretic') }) }
        [IO.File]::WriteAllText($env:OOTA_CARNET, ($carnet | ConvertTo-Json -Depth 5), (New-Object Text.UTF8Encoding $true))
        try {
            $s = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'localiser.ps1') -Quoi 'dossier zorgheretic' -Rapide 2>&1 | Out-String)
            $apres = [IO.File]::ReadAllText($env:OOTA_CARNET, [Text.Encoding]::UTF8) | ConvertFrom-Json
        } finally { Remove-Item Env:\OOTA_CARNET }
        $s | Should Match ([regex]::Escape("MEILLEUR RÉSULTAT : $vrai "))
        $s | Should Match 'carnet corrigé'
        @(@($apres.lieux | Where-Object { $_.chemin -eq $proj })[0].mots) -contains 'zorgheretic' | Should Be $false
    }
}

# 22/11/2026 (test en vrai) : le journal mélangeait UTF-16 (winget) et UTF-8 : « FIN code=… » jamais reconnu, « EN COURS » pour toujours
Describe 'installer.ps1 -Etat : la fin d''une installation est reconnue même dans un journal mal encodé' {
    It 'octet nul devant « FIN code=0 » -> TERMINÉ' {
        $loc = Join-Path $TestDrive 'local'; $j = Join-Path $loc 'oota_installations'; New-Item -ItemType Directory -Force $j | Out-Null
        $octets = [Text.Encoding]::UTF8.GetBytes("DEBUT`r`n") + [Text.Encoding]::Unicode.GetBytes("Installé correctement`r`n") + [byte[]](0) + [Text.Encoding]::UTF8.GetBytes("FIN code=0 22/11/2026`r`n")
        [IO.File]::WriteAllBytes((Join-Path $j 'Essai.Logiciel_20261122_010000.log'), $octets)
        $ancien = $env:LOCALAPPDATA; $env:LOCALAPPDATA = $loc
        try { $s = (& powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.agents\skills\installer-logiciel-verifie\installer.ps1" -Etat 2>&1 | Out-String) } finally { $env:LOCALAPPDATA = $ancien }
        $s | Should Match 'TERMINÉ : installé avec succès'
    }
}

# 23/11/2026 (n°218, test en vrai) : « mode nuit » -> page ouverte, puis Goose a inventé une clé de registre et dit « activé »
Describe 'parametres.ps1 ouvrir : dit que le réglage reste à faire par l''utilisateur' {
    It 'la sortie contient « À FAIRE PAR L''UTILISATEUR »' {
        $src = [IO.File]::ReadAllText("$env:USERPROFILE\.agents\skills\parametres-windows\parametres.ps1", [Text.Encoding]::UTF8)
        $i = $src.IndexOf('OK : page Paramètres ouverte'); $i | Should BeGreaterThan 0
        $src.Substring($i, 900) | Should Match "À FAIRE PAR L'UTILISATEUR"
    }
}

# 23/11/2026 (n°193, test en vrai) : « -Desinstaller obsidian » (un nom) disait « désinstallé, vérifié » sans rien avoir désinstallé
Describe 'installer.ps1 -Desinstaller : pas de « désinstallé » pour un logiciel qui n''était pas là' {
    $inst = "$env:USERPROFILE\.agents\skills\installer-logiciel-verifie\installer.ps1"
    It 'nom inconnu -> PAS INSTALLÉ, code 1, jamais « OK »' {
        $s = (& powershell -NoProfile -ExecutionPolicy Bypass -File $inst -Desinstaller 'zorglub-inexistant-oota' 2>&1 | Out-String)
        $s | Should Match 'PAS INSTALLÉ'; $s | Should Not Match 'OK :'
    }
    It 'n°208 : -Installer d''un logiciel déjà là -> DÉJÀ INSTALLÉ, rien de lancé' {
        $id = 'Microsoft.WindowsTerminal'
        if ((winget list --id $id --exact --accept-source-agreements --disable-interactivity 2>&1 | Out-String) -notmatch [regex]::Escape($id)) { Set-TestInconclusive "$id absent"; return }
        $s = (& powershell -NoProfile -ExecutionPolicy Bypass -File $inst -Installer $id 2>&1 | Out-String)
        $s | Should Match 'DÉJÀ INSTALLÉ'; $s | Should Not Match 'lancée en arrière-plan'
    }
    It 'Ids-Installes lit l''identifiant dans le tableau de winget list' {
        $src = [IO.File]::ReadAllText($inst, [Text.Encoding]::UTF8)
        . ([scriptblock]::Create([regex]::Match($src, '(?s)function Ids-Installes.*?\n\}\r?\n').Value))
        $r = @(Ids-Installes @('   - \ ', 'Nom      ID                Version Source', '------------------------------------------', 'Obsidian Obsidian.Obsidian 1.15.1  winget', 'Mon Outil Editeur.MonOutil 2.0'))
        $r.Count | Should Be 2; $r[0].Id | Should Be 'Obsidian.Obsidian'; $r[0].Nom | Should Be 'Obsidian'; $r[1].Id | Should Be 'Editeur.MonOutil'
    }
}

# 22/11/2026 : <ancien-PC>, Téléchargements… passés de C: à D: ; le carnet gardait les anciens chemins et les ignorait
Describe 'localiser.ps1 : un lieu déplacé sur un autre disque est retrouvé et le carnet corrigé' {
    It 'C:\X absent, D:\X présent -> trouvé sur D: et carnet corrigé' {
        $autre = @(Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Free -ne $null -and $_.Name -ne 'C' } | Select-Object -First 1)
        if (-not $autre.Count) { Set-TestInconclusive 'un seul disque'; return }
        $nom = "oota-essai-zorglubdeplace-$PID"; $neuf = Join-Path $autre[0].Root $nom
        New-Item -ItemType Directory -Force $neuf | Out-Null
        $env:OOTA_CARNET = Join-Path $TestDrive 'lieux-deplace.json'
        $carnet = [ordered]@{ lieux = @([ordered]@{ nom = 'dossier zorglubdeplace'; chemin = "C:\$nom"; type = 'dossier'; mots = @('zorglubdeplace'); source = 'essai'; ajoute = '2026-11-22'; vu = '2026-11-22' }) }
        [IO.File]::WriteAllText($env:OOTA_CARNET, ($carnet | ConvertTo-Json -Depth 5), (New-Object Text.UTF8Encoding $true))
        try {
            $s = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'localiser.ps1') -Quoi 'zorglubdeplace' -SansRetenir 2>&1 | Out-String)
            $s | Should Match ([regex]::Escape("MEILLEUR RÉSULTAT : $neuf"))
            [IO.File]::ReadAllText($env:OOTA_CARNET) | Should Match ([regex]::Escape(($neuf -replace '\\', '\\')))
        } finally { Remove-Item $neuf -Recurse -Force -ErrorAction SilentlyContinue; Remove-Item Env:\OOTA_CARNET }
    }
}

# 21/11/2026 : mode tour par tour d'essai-comme-utilisateur.ps1 (-Ouvrir / -Dire / -Fermer), pour une vraie conversation lue réponse par
# réponse. Sans fenêtre : on vérifie la fin du tour (l'invite « Toi » qui revient APRÈS la phrase tapée) et le nettoyage du texte.
Describe 'essai-comme-utilisateur.ps1 : tour par tour (sans fenêtre)' {
    $env:OOTA_ESSAI_ETAT = Join-Path $TestDrive 'etat.json'
    . (Join-Path $o 'essai-comme-utilisateur.ps1')
    $e = [char]27
    $tour = "s`r`na`r`nl`r`nu`r`nt`r`n`r`n  ${e}7${e}P0;1;0q`"1;1;20#0?A-${e}\${e}8${e}[2C`r`n Réponse directe (qwen3.5)`r`nSalut mon capitaine !`r`n`r`nToi `r`n(micro ouvert : parle ou écris · F2 = couper · F4 = voix)`r`n : "
    It 'pas fini tant que seule la phrase tapée est apparue' { Tour-Fini "salut" | Should Be $false; Tour-Fini '' | Should Be $false }
    It 'fini quand l''invite « Toi … : » revient après la réponse' { Tour-Fini $tour | Should Be $true; Tour-Fini "salut`r`nBonjour`r`nToi: " | Should Be $true }
    It 'seulement le nouveau texte, depuis la fin du tour précédent' { Texte-Nouveau 'abcdef' 4 | Should Be 'ef'; Texte-Nouveau 'abc' 9 | Should Be '' }
    It 'nettoyage : ni icône Sixel, ni écho lettre par lettre, ni invite finale' {
        $n = Nettoyer-Tour $tour
        $n | Should Match '^Réponse directe \(qwen3\.5\)'; $n | Should Match 'Salut mon capitaine !$'
        $n | Should Not Match ([regex]::Escape([string]$e)); $n | Should Not Match 'micro ouvert'
    }
    It '23/11 : les erreurs rattrapées notées par la transcription (pas à l''écran) ne sont pas montrées' {
        $n = Nettoyer-Tour "Réponse`r`nPS>Erreur de terminaison (Invoke-RestMethod) : « délai expiré »`r`n>> Erreur de terminaison () : « arrêt demandé »`r`nSuite du texte`r`nToi: "
        $n | Should Not Match 'Erreur de terminaison'; $n | Should Match 'Suite du texte'
        # 09/12 (2e essai) : une erreur qui cite un JSON coupé s'étale sur plusieurs lignes : elles partent toutes
        $n = Nettoyer-Tour "Toi : 78`r`nPS>Erreur de terminaison (ConvertFrom-Json) : « Chaîne inachevée passée. (518): {`r`n  `"complet`": false,`r`n  `"faits`": `"Memento, Inception`",`r`n  Mon capitaine, voici les films.`r`nToi: "
        $n | Should Not Match 'complet|Erreur de terminaison'; $n | Should Match 'Mon capitaine, voici les films'
    }
    It '-Dire sans fenêtre ouverte : erreur claire qui dit de lancer -Ouvrir' {
        Remove-Item $env:OOTA_ESSAI_ETAT -ErrorAction SilentlyContinue
        $s = try { Lancer-Outil 'essai-comme-utilisateur.ps1' @{ Dire = 'salut' } } catch { "$_" }   # (le message d'erreur passe par stderr)
        $s | Should Match 'aucune fenêtre d.essai ouverte.*-Ouvrir'
    }
    Remove-Item Env:\OOTA_ESSAI_ETAT
}
Describe 'controle-generalisation.ps1 : demandes déjà corrigées, redites autrement (23/11/2026)' {
    $script = Join-Path (Split-Path $ici) 'amelioration\controle-generalisation.ps1'
    $json = Get-Content (Join-Path (Split-Path $ici) 'amelioration\controle-generalisation.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    It 'chaque cas a un id unique, une origine, des phrases et quoi vérifier' {
        @($json.cas).Count | Should BeGreaterThan 9
        @($json.cas | Select-Object -ExpandProperty id -Unique).Count | Should Be @($json.cas).Count
        @($json.cas | Where-Object { -not $_.origine -or -not $_.verifier -or @($_.tours).Count -eq 0 }).Count | Should Be 0
    }
    It 'tirer, noter et faire le bilan (historique à part)' {
        $env:OOTA_GENERALISATION_HISTO = Join-Path $TestDrive 'histo.csv'
        try {
            $s = (& powershell -NoProfile -ExecutionPolicy Bypass -File $script -Tirer -Nombre 3 | ForEach-Object { "$_" }) -join "`n"
            ([regex]::Matches($s, '\[g\d+\]')).Count | Should Be 3
            & powershell -NoProfile -ExecutionPolicy Bypass -File $script -Noter g01 rate 'essai' | Out-Null
            $b = (& powershell -NoProfile -ExecutionPolicy Bypass -File $script -Bilan | ForEach-Object { "$_" }) -join "`n"
            $b | Should Match 'Joués : 1 '; $b | Should Match 'raté .* g01'
        } finally { Remove-Item Env:\OOTA_GENERALISATION_HISTO -ErrorAction SilentlyContinue }
    }
}

Describe 'mesurer-fichiers « contient » et testeur de page « compteur de clics » (23/11/2026)' {
    $d = Join-Path $TestDrive 'mots'; New-Item -ItemType Directory -Force (Join-Path $d 'sous') | Out-Null
    Set-Content (Join-Path $d 'reunion.txt') "Présents : Léa, Karim, Paul." -Encoding UTF8
    Set-Content (Join-Path $d 'sous\autre.md') "Rien ici" -Encoding UTF8
    It 'le fichier qui contient le mot, avec sa ligne' {
        $s = Lancer-Outil 'mesurer-fichiers.ps1' @{ Dossier = $d; Operation = 'contient'; Texte = 'karim' }
        $s | Should Match 'RÉSULTAT : 1 fichier'; $s | Should Match 'reunion\.txt.*Karim'
    }
    It 'aucun fichier : dit lequel des types a été lu' { Lancer-Outil 'mesurer-fichiers.ps1' @{ Dossier = $d; Operation = 'contient'; Texte = 'Zorglub' } | Should Match 'aucun fichier ne contient' }
    It 'un compteur de clics affiché qui ne change jamais = défaut ; un vrai compteur = ok' {
        $mauvais = Join-Path $TestDrive 'mauvais.html'; $bon = Join-Path $TestDrive 'bon.html'
        Set-Content $mauvais '<!DOCTYPE html><html><body><button onclick="document.body.style.backgroundColor=''red''">Couleur</button><div id="clics">Clics : 0</div></body></html>' -Encoding UTF8
        Set-Content $bon '<!DOCTYPE html><html><body><button onclick="clic()">Clique</button><div id="clics">Clics : 0</div><script>let n=0;function clic(){n++;document.getElementById("clics").textContent="Clics : "+n;}</script></body></html>' -Encoding UTF8
        $js = Join-Path (Split-Path $ici) 'equipe\tester_web.js'
        ((& node $js $mauvais) | ConvertFrom-Json).statut | Should Be 'echec'
        ((& node $js $bon) | ConvertFrom-Json).statut | Should Be 'ok'
    }
}

Describe 'localiser.ps1 -Action ouvrir : n''ouvre pas une chose d''un autre genre que celle demandée (02/12 nuit)' {
    It '« dossier zorgfacture » : seul un FICHIER porte ce nom -> ÉCHEC introuvable, rien d''ouvert' {
        $env:OOTA_CARNET = Join-Path $TestDrive 'lieux-genre.json'
        $f = Join-Path $TestDrive 'zorgfacture.pdf'; Set-Content $f 'x'
        $carnet = [ordered]@{ lieux = @([ordered]@{ nom = 'zorgfacture'; chemin = $f; type = 'fichier'; mots = @('zorgfacture') }) }
        [IO.File]::WriteAllText($env:OOTA_CARNET, ($carnet | ConvertTo-Json -Depth 5), (New-Object Text.UTF8Encoding $true))
        try { $s = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'localiser.ps1') -Quoi 'dossier zorgfacture' -SansRetenir -Rapide -Action ouvrir 2>&1 | Out-String) } finally { Remove-Item Env:\OOTA_CARNET }
        $s | Should Match 'ÉCHEC : dossier « zorgfacture » introuvable'
        $s | Should Not Match 'OUVERT :'
    }
}
Describe 'texte-image.ps1 : le texte d''une image, par la reconnaissance de Windows (chantier 5, 02/12)' {
    It 'une image fabriquée avec un texte français accentué est relue ; un fichier qui n''est pas une image est refusé' {
        Add-Type -AssemblyName System.Drawing
        $img = Join-Path $TestDrive 'facture test.png'
        $b = New-Object Drawing.Bitmap 1200, 260; $g = [Drawing.Graphics]::FromImage($b); $g.Clear([Drawing.Color]::White); $g.TextRenderingHint = 'AntiAlias'
        $g.DrawString("Facture à régler avant le 15 décembre`nMontant : 87,50 euros", (New-Object Drawing.Font 'Arial', 30), [Drawing.Brushes]::Black, 30, 30); $b.Save($img, [Drawing.Imaging.ImageFormat]::Png); $g.Dispose(); $b.Dispose()
        $s = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'texte-image.ps1') -Fichier $img 2>&1 | Out-String)
        if ($s -match '^ÉCHEC : la reconnaissance de texte de Windows n.est pas disponible') { $s | Should Match 'Paramètres' }   # PC sans la langue (bac à sable)
        else {
            $s | Should Match '^TEXTE LU : facture test\.png \(\d+ lignes'
            $s | Should Match 'régler avant le 15 décembre'
            $s | Should Match '87,50'
        }
        $txt = Join-Path $TestDrive 'notes.txt'; Set-Content $txt 'x'
        (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'texte-image.ps1') -Fichier $txt 2>&1 | Out-String) | Should Match "ÉCHEC : « notes\.txt » n'est ni une image ni un PDF"
    }
}
Describe 'localiser.ps1 : vitesse pour un dossier introuvable (02/12, 25 s -> 14 s)' {
    It 'un DOSSIER ou un FICHIER nommé ne se cherche pas sur Internet ; un site, si' {
        $env:OOTA_CARNET = Join-Path $TestDrive 'lieux-vide.json'
        [IO.File]::WriteAllText($env:OOTA_CARNET, '{"lieux":[]}', (New-Object Text.UTF8Encoding $true))
        try {
            $s = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'localiser.ps1') -Quoi 'le dossier Zorgplombier Qwyx 2019' -SansRetenir 2>&1 | Out-String)
        } finally { Remove-Item Env:\OOTA_CARNET }
        $s | Should Match 'dans : .*carte du PC'
        $s | Should Not Match '; Internet'
    }
    It 'index du disque : seul le NOM compte, et le nom qui a tous les mots passe devant 900 noms qui n''en ont qu''un' {
        $env:OOTA_CARNET = Join-Path $TestDrive 'lieux-vide2.json'
        [IO.File]::WriteAllText($env:OOTA_CARNET, '{"lieux":[]}', (New-Object Text.UTF8Encoding $true))
        $bon = Join-Path $TestDrive 'Zorgfactures Qwyxplombier'; New-Item -ItemType Directory -Force $bon | Out-Null
        $lignes = @(1..900 | ForEach-Object { "$TestDrive\zorgfacture-$_.pdf" }) + @("$TestDrive\Zorgfactures Qwyxplombier\rien.txt", "$TestDrive\Qwyxplombier-parent\autre.txt", $bon)
        $env:OOTA_INDEX_DISQUE = Join-Path $TestDrive 'index.txt'
        [IO.File]::WriteAllLines($env:OOTA_INDEX_DISQUE, [string[]]$lignes, (New-Object Text.UTF8Encoding $false))
        try { $s = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $o 'localiser.ps1') -Quoi 'dossier Zorgfactures Qwyxplombier' -SansRetenir 2>&1 | Out-String) }
        finally { Remove-Item Env:\OOTA_CARNET, Env:\OOTA_INDEX_DISQUE }
        $s | Should Match ('MEILLEUR RÉSULTAT : ' + [regex]::Escape($bon))
        $s | Should Match 'index du disque \(90[0-9] candidats'
    }
}
