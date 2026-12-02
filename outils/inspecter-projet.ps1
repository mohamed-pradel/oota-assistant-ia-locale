# Inspecter un projet (dossier local ou dépôt GitHub) AVANT de l'installer : type, outils nécessaires, déjà là / manquants,
# commande de lancement. LECTURE SEULE (sauf -Depot : copie du dépôt dans le dossier Projets si elle n'existe pas encore).
# 15/11/2026 : « installe OOTA-V2 et fais marcher le site » -> Goose a fait 10 commandes de lecture, rempli sa mémoire et n'a jamais
# répondu (12 min). Ce script fait tout le repérage en UNE commande, pour que le 4B puisse répondre puis installer.
# Usage : inspecter-projet.ps1 -Depot compte/nom     (copie dans C:\Users\<utilisateur>\Projets\nom si besoin)
#         inspecter-projet.ps1 -Dossier "C:\chemin\du\projet"
param([string]$Depot = '', [string]$Dossier = '')
$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

# 15/11 (soir) : « -Dossier "oOTA-v2" » (nom seul) -> « dossier introuvable », 2 fois : Goose ne travaille pas dans le dossier Projets.
# Un nom seul est cherché dans C:\Users\<utilisateur>\Projets ; sinon c'est peut-être le nom d'un dépôt GitHub.
if ($Dossier -and $Dossier -notmatch '[\\/:]' -and -not (Test-Path $Dossier)) {
    $p = Join-Path "$env:USERPROFILE\Projets" $Dossier
    if (Test-Path $p) { $Dossier = $p } elseif (-not $Depot) { $Depot = $Dossier; $Dossier = '' }
}
if ($Depot) {
    $Depot = $Depot.Trim() -replace '^https?://github\.com/', '' -replace '\.git$', '' -replace '/+$', ''
    if ($Depot -notmatch '/') {   # nom seul : on cherche le compte dans la liste des dépôts
        $trouve = @(gh repo list --limit 100 --json nameWithOwner --jq '.[].nameWithOwner' 2>$null | Where-Object { ($_ -split '/')[1] -ieq $Depot })
        if ($trouve.Count) { $Depot = $trouve[0] } else { Write-Output "ERREUR : dépôt « $Depot » introuvable dans tes dépôts GitHub (gh repo list)."; exit 1 }
    }
    # 29/11/2026 (n°78) : Heretic avait été copié deux fois (Projets\heretic et Desktop\All projects\heretic). Une copie déjà présente
    # ailleurs (même nom, même dépôt) est reprise au lieu d'en faire une deuxième.
    if (-not $Dossier) {
        $nomD = ($Depot -split '/')[1]
        $existant = @("$env:USERPROFILE\Projets", (Join-Path ([Environment]::GetFolderPath('Desktop')) 'All projects'), [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('MyDocuments')) |
            ForEach-Object { Join-Path $_ $nomD } | Where-Object { Test-Path (Join-Path $_ '.git') } |
            Where-Object { (git -C $_ remote get-url origin 2>$null) -match [regex]::Escape($Depot) } | Select-Object -First 1
        $Dossier = if ($existant) { $existant } else { Join-Path "$env:USERPROFILE\Projets" $nomD }
    }
    if (-not (Test-Path (Join-Path $Dossier '.git'))) {
        New-Item -ItemType Directory -Force (Split-Path $Dossier) | Out-Null
        Write-Output "Copie du dépôt $Depot dans $Dossier …"
        git -c http.sslBackend=schannel clone --quiet "https://github.com/$Depot.git" "$Dossier" 2>&1 | ForEach-Object { "  $_" }
        if (-not (Test-Path (Join-Path $Dossier '.git'))) { Write-Output "ERREUR : la copie a échoué (voir le message ci-dessus)."; exit 1 }
    } else { Write-Output "Copie déjà présente : $Dossier" }
}
if (-not $Dossier -or -not (Test-Path $Dossier)) { Write-Output "ERREUR : dossier introuvable : $Dossier"; exit 1 }
$Dossier = (Resolve-Path $Dossier).Path
# Vrai si l'utilisateur courant peut écrire dans ce dossier (ou dans le dossier de ce fichier) : essai réel, fichier aussitôt supprimé
function Peut-Ecrire([string]$chemin) {
    $d = if (Test-Path $chemin -PathType Leaf) { Split-Path $chemin } else { $chemin }
    $t = Join-Path $d ".oota-essai-$PID.tmp"
    try { [IO.File]::WriteAllText($t, 'x'); Remove-Item $t -Force; return $true } catch { return $false }
}
function Lire($nom) { $p = Join-Path $Dossier $nom; if (Test-Path $p) { [IO.File]::ReadAllText($p) } else { $null } }
function Outil($nom, $argVersion = '--version') {
    $g = Get-Command $nom -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $g) { return $null }
    $v = try { (& $nom $argVersion 2>&1 | Select-Object -First 1 | Out-String).Trim() } catch { '?' }
    if ($v.Length -gt 70) { $v = $v.Substring(0, 70) }
    return $v
}

$types = @(); $besoins = [ordered]@{}; $etapes = @(); $lancer = ''; $adresse = ''
$composer = Lire 'composer.json'; $package = Lire 'package.json'
$readmeF = Get-ChildItem $Dossier -Filter 'README*' -File -ErrorAction SilentlyContinue | Select-Object -First 1
$readmeT = if ($readmeF) { [IO.File]::ReadAllText($readmeF.FullName) } else { '' }
# La base : .env.local (réglage de CE PC) > exemple du README > .env (souvent la valeur par défaut du framework, ex. postgresql pour Symfony)
$env_ = ''
foreach ($src in @((Lire '.env.local'), $readmeT, (Lire '.env'), (Lire '.env.example'))) { if ($src -and $src -match '(?m)DATABASE_URL\s*=\s*"?[a-z0-9]+:') { $env_ = $src; break } }
if ($composer) {
    $c = $composer | ConvertFrom-Json
    $phpV = if ($c.require.php) { $c.require.php } else { 'oui' }
    $besoins['php'] = "PHP $phpV"; $besoins['composer'] = 'Composer'
    $estSymfony = [bool]($c.require.PSObject.Properties.Name -match '^symfony/(framework-bundle|runtime)$')
    $estLaravel = Test-Path (Join-Path $Dossier 'artisan')
    if ($estSymfony) { $types += "Symfony ($((@($c.require.PSObject.Properties | Where-Object Name -eq 'symfony/framework-bundle').Value)))"; $besoins['symfony'] = 'Symfony CLI (conseillé, sinon php -S)' }
    elseif ($estLaravel) { $types += 'Laravel' } else { $types += 'PHP' }
    $ext = @($c.require.PSObject.Properties.Name | Where-Object { $_ -like 'ext-*' }) -replace '^ext-', ''
    foreach ($l in ($readmeT -split "`n" | Where-Object { $_ -match '(?i)extension' })) { $ext += @([regex]::Matches($l, '`([a-z_0-9]+)`') | ForEach-Object { $_.Groups[1].Value }) }
    $ext = @($ext | Select-Object -Unique)
    if ($ext) { $besoins['extensions php'] = ($ext -join ', ') }
    $etapes += 'composer install --no-interaction'
    if ($estSymfony) { $lancer = if (Get-Command symfony -ErrorAction SilentlyContinue) { 'symfony server:start -d --no-tls' } else { "php -S 127.0.0.1:8000 -t public ""C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\routeur-php.php""   (le dernier mot est le routeur d'oOTA : il sert les vrais fichiers et passe le reste à l'application ; sans lui, le CSS et le JS de Symfony répondent 404 et le site s'affiche sans style)" }; $adresse = 'http://127.0.0.1:8000' }   # 16/11 : CSS/JS en 404 avec « php -S -t public » seul
    elseif ($estLaravel) { $lancer = 'php artisan serve'; $adresse = 'http://127.0.0.1:8000' }
}
if ($package) {
    $p = $package | ConvertFrom-Json
    $types += 'Node.js'; $besoins['node'] = 'Node.js + npm'
    $etapes += 'npm install'
    if (-not $lancer) {
        $s = $p.scripts
        if ($s.dev) { $lancer = 'npm run dev' } elseif ($s.start) { $lancer = 'npm start' }
    } elseif ($p.scripts.build) { $etapes += 'npm run build   (fichiers CSS/JS du site)' }
}
$configPy = @()
$pyproject = Lire 'pyproject.toml'; $reqPy = Lire 'requirements.txt'; $setupPy = "$(Lire 'setup.py')`n$(Lire 'setup.cfg')"
if ($reqPy -or $pyproject -or $setupPy.Trim()) {
    $types += 'Python'; $besoins['python'] = 'Python'
    # 29/11/2026 (n°76 à 81, installation de Heretic du 24/11) : un outil Python en ligne de commande a été pris pour un site (port 8000),
    # installé 3 fois dont une dans le Python de l'utilisateur, avec PyTorch sans carte graphique (« No GPU detected » ignoré), puis
    # essayé avec un modèle trop gros pour la carte. Le repérage dit maintenant : les COMMANDES que le projet déclare, l'environnement
    # propre au projet, la bonne version de PyTorch pour la carte, et quelle taille de modèle tient dedans.
    $deps = "$reqPy`n$pyproject`n$setupPy"
    $cmds = @()
    foreach ($bloc in 'project\.scripts', 'tool\.poetry\.scripts') { if ($pyproject -and $pyproject -match "(?ms)^\[$bloc\]\s*\r?\n(.*?)(?=^\[|\z)") { $cmds += @([regex]::Matches($Matches[1], '(?m)^\s*"?([A-Za-z0-9_.-]+)"?\s*=') | ForEach-Object { $_.Groups[1].Value }) } }
    $cmds += @([regex]::Matches($setupPy, '["'']?([A-Za-z0-9_.-]+)\s*=\s*[A-Za-z_][\w.]*:[A-Za-z_]\w*') | ForEach-Object { $_.Groups[1].Value })
    $cmds = @($cmds | Select-Object -Unique)
    $estWebPy = $deps -match '(?im)^\s*"?(flask|django|fastapi|streamlit|gradio|uvicorn)\b'
    $venvPy = Join-Path $Dossier '.venv\Scripts\python.exe'
    $etapes += "python -m venv .venv   (environnement propre à CE projet, dans son dossier : rien dans le Python de l'utilisateur ; $(if (Test-Path $venvPy) { 'il existe déjà : garde-le, ne le refais pas' } else { "il n'existe pas encore" }))"
    if ($deps -match '(?im)^\s*"?torch\b|["\s,]torch[>=<~!\s"]') {
        $gpu = try { (& nvidia-smi --query-gpu=name,memory.total --format=csv,noheader,nounits 2>$null | Select-Object -First 1) } catch { '' }
        if ($gpu -and $gpu -match '^(.+?),\s*(\d+)') {
            $nomGpu = $Matches[1].Trim(); $vramGo = [math]::Round([int]$Matches[2] / 1024, 1)
            $etapes += '.venv\Scripts\python -m pip install torch --index-url https://download.pytorch.org/whl/cu126   (AVANT le reste : sinon pip prend PyTorch « +cpu », sans la carte graphique)'
            $configPy += "carte graphique : $nomGpu, $vramGo Go. Taille de modèle qui tient, calcul compris : en 16 bits (bf16) environ 2,5 Go par milliard de paramètres, en 4 bits environ 1,2 Go ; ici au plus ~$([math]::Max(1, [math]::Floor($vramGo / 2.5 * 0.8)))B en 16 bits et ~$([math]::Floor($vramGo / 1.2 * 0.8))B en 4 bits (un 7B en bf16 = 14 Go de poids : ne tient pas). Choisis le modèle d'après ces chiffres, avec l'option 4 bits de l'outil s'il en a une"
        } else { $configPy += "pas de carte NVIDIA vue (nvidia-smi) : PyTorch tournera sur le processeur, lentement" }
        if ($pyproject -match '(?m)^\[tool\.uv') { $configPy += "le projet a des réglages uv (« [tool.uv] ») : « uv sync » impose son index (souvent PyTorch « +cpu ») ; installe avec le pip du .venv (étapes ci-dessous) ou « uv pip install --no-config »" }
        if (Test-Path $venvPy) {
            $t = (& $venvPy -c "import torch; print(torch.__version__, torch.cuda.is_available())" 2>$null | Select-Object -First 1)
            $configPy += "PyTorch dans .venv : $(if ($t) { "$t$(if ($t -match 'False$') { ' -> PAS de carte graphique : réinstalle torch avec l''index cu126' })" } else { 'pas encore installé' })"
        }
        $etapes += 'vérifier la carte : .venv\Scripts\python -c "import torch; print(torch.cuda.is_available())"   (doit afficher True ; un avertissement « No GPU detected » dans une sortie veut dire False)'
    }
    $etapes += $(if ($reqPy) { '.venv\Scripts\python -m pip install -r requirements.txt' } else { '.venv\Scripts\python -m pip install -e .' })
    if ($cmds.Count -and -not $estWebPy) {
        $types += "programme en ligne de commande ($($cmds -join ', ')) : PAS un site, il n'a ni adresse ni port"
        $lancer = ".venv\Scripts\$($cmds[0]).exe --help   (son aide dit quoi lui donner ; la partie « usage » du README montre des exemples)"
    }
}
if (Test-Path (Join-Path $Dossier 'index.html')) { if (-not $types) { $types += 'page web simple' }; if (-not $lancer) { $lancer = 'Invoke-Item index.html (ouvrir dans le navigateur)' } }
# Base de données (fichier .env : DATABASE_URL)
$base = ''
if ($env_ -and $env_ -match '(?m)DATABASE_URL\s*=\s*"?([a-z0-9]+):') {
    $base = $Matches[1]
    switch -Regex ($base) {
        'mysql|mariadb' { $besoins['base'] = 'MySQL / MariaDB (serveur de base de données)' }
        'postgres'      { $besoins['base'] = 'PostgreSQL (serveur de base de données)' }
        'sqlite'        { $besoins['base'] = 'SQLite (fichier, rien à installer)' }
    }
    if ($composer -and $composer -match 'doctrine/') { $etapes += 'php bin/console doctrine:database:create --if-not-exists ; php bin/console doctrine:migrations:migrate --no-interaction' }
    # contenu de démonstration (fixtures) : sans lui, le site s'ouvre mais reste vide
    if ($composer -and $composer -match 'doctrine-fixtures-bundle') { $etapes += 'php bin/console doctrine:fixtures:load --no-interaction   (contenu de démonstration)' }
}
if (Test-Path (Join-Path $Dossier 'docker-compose.yml')) { $besoins['docker'] = 'Docker (facultatif : le projet a un docker-compose.yml)' }

# Ce qui est déjà installé
$present = [ordered]@{}; $manque = @(); $config = @($configPy)
$verif = @{ php = { Outil php '-v' }; composer = { Outil composer '--version' }; symfony = { Outil symfony 'version' }; node = { Outil node '--version' }; python = { Outil python '--version' }; docker = { Outil docker '--version' }
            base = { if ($base -match 'sqlite') { 'rien à installer' } elseif ($base -match 'postgres') { Outil psql '--version' } else { $m = Outil mysql '--version'; if (-not $m) { $m = Outil mariadb '--version' }; if (-not $m -and (Get-Service -Name 'MySQL*', 'MariaDB*' -ErrorAction SilentlyContinue)) { 'service Windows présent' } else { $m } } } }
foreach ($k in $besoins.Keys) {
    if ($k -eq 'extensions php') { continue }
    $v = if ($verif[$k]) { & $verif[$k] } else { 'à vérifier' }
    if ($v) { $present[$k] = $v } else { $manque += "$k : $($besoins[$k])" }
}
if ($besoins['extensions php'] -and $present['php']) {
    $mods = (php -m 2>$null) -join ' '
    $absentes = @(($besoins['extensions php'] -split ', ') | Where-Object { $mods -notmatch "(?i)\b$_\b" })
    if ($absentes) {
        $manque += "extensions PHP à activer : $($absentes -join ', ') (outil pc__php_extensions)"
        # 15/11 (soir) : Goose a modifié 3 fois C:\Program Files\PHP\php.ini -> « Accès refusé » : le dire AVANT qu'il essaie
        # 16/11 : PHPRC = « . » (chemin relatif) enregistré pour l'utilisateur : PHP cherchait son php.ini dans le dossier courant de CHAQUE commande
        foreach ($portee in 'User', 'Process') {
            $rc = [Environment]::GetEnvironmentVariable('PHPRC', $portee)
            if ($rc) { $config += "variable PHPRC ($(if ($portee -eq 'User') { "enregistrée pour l'utilisateur" } else { 'de cette commande' })) = « $rc »$(if (-not [IO.Path]::IsPathRooted($rc)) { ' : chemin RELATIF, PHP lit alors un php.ini différent selon le dossier où il est lancé ; mets un chemin complet' } elseif (-not (Test-Path (Join-Path $rc 'php.ini')) -and -not (Test-Path $rc -PathType Leaf)) { ' : aucun php.ini dans ce dossier' })"; break }
        }
        $iniPhp = ((php --ini 2>$null) -join "`n") -replace '(?s).*Loaded Configuration File:\s*([^\r\n]+).*', '$1'
        if ($iniPhp -and (Test-Path $iniPhp.Trim())) {
            $iniPhp = $iniPhp.Trim()
            $config += "php.ini utilisé : $iniPhp ($(if (Peut-Ecrire $iniPhp) { 'modifiable par toi' } else { 'protégé : pas modifiable sans droits administrateur' }))"
            # 16/11 : Goose a cherché sur Internet des DLL à télécharger alors qu'elles étaient déjà là : il suffisait de les activer
            $extDir = (php -r "echo ini_get('extension_dir');" 2>$null)
            if ($extDir -and -not [IO.Path]::IsPathRooted($extDir)) { $extDir = Join-Path (Split-Path (Get-Command php).Source) $extDir }
            if ($extDir -and (Test-Path $extDir)) {
                $extDir = (Resolve-Path $extDir).Path
                $dispo = @($absentes | Where-Object { Test-Path (Join-Path $extDir "php_$_.dll") }); $sansDll = @($absentes | Where-Object { $_ -notin $dispo })
                if ($dispo) { $config += "extensions déjà présentes dans $extDir (rien à télécharger, seulement à activer) : $($dispo -join ', ')" }
                if ($sansDll) { $config += "extensions absentes de $extDir (à télécharger, même version que PHP) : $($sansDll -join ', ')" }
            }
        }
    }
}
# 15/11/2026 (nuit) : « could not find driver » a été lu comme « MariaDB manque » (2 h perdues). Le repérage montre maintenant l'état
# RÉEL de la configuration : la connexion que le projet utilise vraiment aujourd'hui (.env.local, sinon la dernière ligne active du
# .env), si PHP a son pilote, et si le serveur de base est installé ET lancé (un logiciel installé n'est pas forcément démarré).
function Url-Active([string]$t) { if (-not $t) { return '' }; $l = @(($t -split "`n") | Where-Object { $_ -match '^\s*DATABASE_URL\s*=' }); if ($l) { (($l[-1] -split '=', 2)[1]).Trim().Trim('"') } else { '' } }
$urlLocale = Url-Active (Lire '.env.local'); $urlEnv = Url-Active (Lire '.env')
$urlActive = if ($urlLocale) { $urlLocale } else { $urlEnv }
if ($urlActive) {
    $pilote = ($urlActive -split ':', 2)[0]
    $sourceUrl = if ($urlLocale) { '.env.local' } else { '.env (valeur par défaut du projet)' }
    $config += "connexion à la base utilisée aujourd'hui : $pilote (fichier $sourceUrl)"
    $pdo = switch -Regex ($pilote) { 'mysql|mariadb' { 'pdo_mysql' } 'postgres|pgsql' { 'pdo_pgsql' } 'sqlite' { 'pdo_sqlite' } default { '' } }
    if ($pdo -and $present['php']) {
        $modsP = (php -m 2>$null) -join ' '
        if ($modsP -notmatch "(?i)\b$pdo\b") { $config += "PHP n'a pas le pilote $pdo : avec cette connexion, Doctrine affiche « could not find driver »" }
    }
    $readmeUrl = if ($readmeT -match '(?m)DATABASE_URL\s*=\s*"?([a-z0-9]+):') { $Matches[1] } else { '' }
    if (-not $urlLocale -and $readmeUrl -and $readmeUrl -ne $pilote) { $config += "le README demande une connexion $readmeUrl dans .env.local, qui n'existe pas encore : le projet utilise donc encore $pilote" }
}
if ($besoins['base'] -match 'MySQL|MariaDB') {
    $dossierBase = @(Get-ChildItem 'C:\Program Files', 'C:\Program Files (x86)' -Directory -ErrorAction SilentlyContinue | Where-Object Name -match '^(MariaDB|MySQL)' | ForEach-Object { $_.FullName })
    $svc = @(Get-Service -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '(?i)maria|mysql' -or $_.DisplayName -match '(?i)maria|mysql' })
    $ecoute = [bool](Get-NetTCPConnection -LocalPort 3306 -State Listen -ErrorAction SilentlyContinue)
    if ($dossierBase) { $config += "serveur de base installé dans : $($dossierBase -join ' ; ')" }
    if ($svc) { $config += "service Windows : $(($svc | ForEach-Object { "$($_.Name) ($($_.Status))" }) -join ' ; ')" } elseif ($dossierBase) { $config += "aucun service Windows MariaDB/MySQL : le serveur est installé mais pas lancé" }
    $config += "port 3306 : $(if ($ecoute) { 'un serveur écoute' } else { 'personne n''écoute (aucune base joignable)' })"
    # 15/11 (soir) : sans service, Goose ne savait pas quoi lancer ; il lui faut les FAITS : le programme serveur, son fichier de réglages,
    # et si l'utilisateur peut écrire dans le dossier des données (sinon tout ce qui suit demandera les droits administrateur).
    foreach ($d in $dossierBase) {
        $exe = @('mariadbd.exe', 'mysqld.exe' | ForEach-Object { Join-Path $d "bin\$_" } | Where-Object { Test-Path $_ }) | Select-Object -First 1
        $ini = @((Join-Path $d 'data\my.ini'), (Join-Path $d 'my.ini') | Where-Object { Test-Path $_ }) | Select-Object -First 1
        if ($exe) { $config += "programme serveur : $exe$(if ($ini) { " ; fichier de réglages : $ini" })" }
        $data = Join-Path $d 'data'
        if (Test-Path $data) { $config += "dossier des données : $data ($(if (Peut-Ecrire $data) { 'modifiable par toi sans droits administrateur' } else { 'protégé : droits administrateur nécessaires' }))" }
    }
    # 16/11 : MariaDB lancé à la main (sans service) écoutait sur 3306, mais le repérage disait encore « pas lancée »
    if ($dossierBase -and $manque -match '^base') {
        $manque = @($manque | Where-Object { $_ -notmatch '^base' })
        if (-not $ecoute) { $manque += "base : installée mais pas lancée (voir CONFIGURATION)" } else { $present['base'] = 'serveur lancé (port 3306 écoute)' }
    }
}

# Compte rendu
Write-Output "PROJET : $Dossier"
Write-Output "TYPE : $(if ($types) { $types -join ' + ' } else { 'inconnu (lis le README)' })"
$readme = $readmeF
if ($readme) {
    $lignes = @(Get-Content $readme.FullName -Encoding UTF8 -TotalCount 400)
    $i = 0; for ($n = 0; $n -lt $lignes.Count; $n++) { if ($lignes[$n] -match '(?i)^#+.*(install|d[eé]marr|lancer|getting started|setup|usage)') { $i = $n; break } }
    if ($i) { Write-Output "README (partie installation) :"; $lignes[$i..([math]::Min($i + 14, $lignes.Count - 1))] | ForEach-Object { "  $_" } }
}
Write-Output "BESOIN : $(if ($besoins.Count) { ($besoins.Values) -join ' ; ' } else { 'rien de particulier détecté' })"
Write-Output "DÉJÀ INSTALLÉ : $(if ($present.Count) { ($present.Keys | ForEach-Object { "$_ ($($present[$_]))" }) -join ' ; ' } else { 'rien' })"
Write-Output "MANQUE : $(if ($manque) { $manque -join ' ; ' } else { 'rien' })"
if ($config) { Write-Output "CONFIGURATION (état réel sur ce PC) :"; $config | ForEach-Object { "  - $_" } }
if ($etapes) { Write-Output "ÉTAPES D'INSTALLATION (dans le dossier du projet) :"; $n = 0; $etapes | ForEach-Object { $n++; "  $n. $_" } }
if ($lancer) { Write-Output "LANCEMENT : $lancer$(if ($adresse) { "   puis vérifier $adresse" })" }
Write-Output "DÉPENDANCES DÉJÀ INSTALLÉES : $(if (Test-Path (Join-Path $Dossier 'vendor')) { 'vendor (PHP) oui' } else { 'vendor non' }) ; $(if (Test-Path (Join-Path $Dossier 'node_modules')) { 'node_modules oui' } else { 'node_modules non' })"
