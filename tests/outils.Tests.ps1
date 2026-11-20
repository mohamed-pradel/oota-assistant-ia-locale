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
        foreach ($n in 'localiser', 'mesurer_fichiers', 'inspecter_projet', 'lancer_en_fond', 'tester_page', 'php_extensions') { $noms -contains $n | Should Be $true }
    }
    It 'chaque outil a une description et un schéma' { foreach ($t in $rep[2].result.tools) { $t.description | Should Not BeNullOrEmpty; $t.inputSchema.type | Should Be 'object' } }
    It 'tools/call mesurer_fichiers lance le vrai script (2 fichiers)' { $rep[3].result.content[0].text | Should Match 'RÉSULTAT : 2 fichier'; $rep[3].result.isError | Should Be $false }
    It 'un outil inventé -> erreur claire' { $rep[4].result.isError | Should Be $true; $rep[4].result.content[0].text | Should Match 'Outil inconnu' }
    It 'une méthode inconnue -> erreur JSON-RPC -32601' { $rep[5].error.code | Should Be -32601 }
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
    Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
}
# 20/11/2026 : test de seance-surveillee.ps1 archivé avec le script (sauvegardes\rangement-20261120\tests\)
