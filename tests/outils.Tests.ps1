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
