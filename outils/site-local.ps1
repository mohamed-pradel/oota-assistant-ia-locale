# Site web local d'un projet (oOTA-v2…) : état, lancer, arrêter (17/11/2026, idée n°2).
# Pourquoi : « lance mon site oota-v2 », « relance-le », « est-ce que mon site marche ? », « répare-le » ont pris 72 sessions de Goose
# en 30 jours (rapport amelioration\taches-goose.py), sans outil : Goose refaisait le repérage, se trompait de commande ou de port.
# Ici, la méthode qui a marché le 16/11 est écrite une fois : base de données d'abord (MariaDB, réglages d'origine), puis le serveur
# (php -S + routeur d'oOTA, ou un serveur simple pour une page HTML), puis la page ET ses ressources testées, puis le navigateur.
#   site-local.ps1 -Action etat    -Projet oota-v2
#   site-local.ps1 -Action lancer  -Projet oota-v2 [-Port 8000] [-SansNavigateur]
#   site-local.ps1 -Action arreter -Projet oota-v2
param([ValidateSet('etat', 'lancer', 'arreter')][string]$Action = 'etat', [string]$Projet = '', [int]$Port = 0, [switch]$SansNavigateur,
      [string]$DossierProjets = (Join-Path $env:USERPROFILE 'Projets'))
$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$fichierSites = Join-Path $env:LOCALAPPDATA 'oOTA\sites.json'

function Normaliser([string]$t) { ($t.ToLower() -replace '[^a-z0-9]', '') }
function Trouver-Projet([string]$nom) {
    if ($nom -and [IO.Path]::IsPathRooted($nom) -and (Test-Path -LiteralPath $nom -PathType Container)) { return (Get-Item -LiteralPath $nom).FullName }
    if (-not (Test-Path $DossierProjets)) { return $null }
    $n = Normaliser $nom
    $tous = @(Get-ChildItem $DossierProjets -Directory)
    $exact = @($tous | Where-Object { (Normaliser $_.Name) -eq $n })
    if ($exact.Count) { return $exact[0].FullName }
    $proches = @($tous | Where-Object { $n -and ((Normaliser $_.Name).Contains($n) -or $n.Contains((Normaliser $_.Name))) })
    if ($proches.Count -eq 1) { return $proches[0].FullName }
    if (-not $n -and $tous.Count -eq 1) { return $tous[0].FullName }   # un seul projet : « lance mon site »
    return $null
}
function Lire-Sites { try { $o = [IO.File]::ReadAllText($fichierSites) | ConvertFrom-Json; $h = @{}; foreach ($p in $o.PSObject.Properties) { $h[$p.Name] = $p.Value }; $h } catch { @{} } }
function Ecrire-Sites($h) { New-Item -ItemType Directory -Force (Split-Path $fichierSites) | Out-Null; [IO.File]::WriteAllText($fichierSites, ($h | ConvertTo-Json -Depth 4), (New-Object Text.UTF8Encoding $false)) }
function Port-Ecoute([int]$p) { [bool](Get-NetTCPConnection -State Listen -LocalPort $p -ErrorAction SilentlyContinue) }
function Type-Projet([string]$d) {
    if (Test-Path (Join-Path $d 'public\index.php')) { return 'php' }
    if (Test-Path (Join-Path $d 'index.html')) { return 'html' }
    if (Test-Path (Join-Path $d 'public\index.html')) { return 'html-public' }
    return ''
}
function Base-Donnees([string]$d) {
    # « mysql://…@127.0.0.1:3306/… » dans .env.local, sinon .env : il faut une base MariaDB / MySQL sur ce port
    foreach ($f in '.env.local', '.env') {
        $c = Join-Path $d $f
        if (Test-Path $c) {
            $l = Get-Content $c -Encoding UTF8 | Where-Object { $_ -match '^\s*DATABASE_URL\s*=' } | Select-Object -Last 1
            if ($l) { if ($l -match '(?i)mysql://[^@]*@(127\.0\.0\.1|localhost):(\d+)') { return [int]$Matches[2] } else { return 0 } }
        }
    }
    return 0
}
function Tester([int]$p, [string]$d) { (& (Join-Path $ici 'tester-page.ps1') -Adresse "http://127.0.0.1:$p" -Dossier $d 2>&1 | ForEach-Object { "$_" }) }
function Verdict($lignes) {
    $t = $lignes -join "`n"
    if ($t -match 'CODE HTTP : 2\d\d' -and $t -notmatch 'RESSOURCES EN ERREUR') { return 'MARCHE' }
    if ($t -match 'CODE HTTP : aucun') { return 'NE RÉPOND PAS' }
    return 'CASSÉ'
}

$dossier = Trouver-Projet $Projet
if (-not $dossier) {
    $liste = if (Test-Path $DossierProjets) { (@(Get-ChildItem $DossierProjets -Directory | ForEach-Object Name) -join ', ') } else { '(aucun)' }
    "ÉCHEC : projet « $Projet » introuvable dans $DossierProjets. Projets présents : $liste."; exit 1
}
if ($dossier -match '\\Assistant oOTA(\\|$)') { "REFUSÉ : c'est le dossier d'oOTA elle-même, pas un site à lancer."; exit 1 }
$nom = Split-Path $dossier -Leaf
$sites = Lire-Sites
$info = $sites[$nom]
if (-not $Port) { $Port = if ($info -and $info.port) { [int]$info.port } else { 8000 } }
$type = Type-Projet $dossier
"PROJET : $nom ($dossier) ; type : $(if ($type) { $type } else { 'inconnu' }) ; adresse : http://127.0.0.1:$Port"

if ($Action -eq 'etat') {
    if (-not (Port-Ecoute $Port)) { "ÉTAT : ARRÊTÉ (rien n'écoute sur le port $Port). Pour le lancer : site-local.ps1 -Action lancer -Projet $nom"; exit 0 }
    $t = Tester $Port $dossier; $t
    "ÉTAT : $(Verdict $t)"; exit 0
}

if ($Action -eq 'arreter') {
    $pids = @(); if ($info -and $info.serveur) { $pids += [int]$info.serveur }
    $pids += @(Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue | Select-Object -ExpandProperty OwningProcess -Unique)
    $arretes = @()
    foreach ($id in ($pids | Select-Object -Unique)) {
        $pr = Get-CimInstance Win32_Process -Filter "ProcessId = $id" -ErrorAction SilentlyContinue
        if ($pr -and $pr.Name -match '^(php|python\d*|node)\.exe$') { Stop-Process -Id $id -Force -ErrorAction SilentlyContinue; $arretes += "$($pr.Name) (PID $id)" }
        elseif ($pr) { "PAS ARRÊTÉ : le port $Port est tenu par $($pr.Name) (PID $id), qui n'est pas un serveur de site lancé par oOTA." }
    }
    Start-Sleep -Milliseconds 800
    if ($arretes.Count) { "ARRÊTÉ : $($arretes -join ', ') ; port $Port libre : $(-not (Port-Ecoute $Port)). La base de données reste allumée (d'autres projets peuvent s'en servir)." } else { "RIEN À ARRÊTER : aucun serveur de ce site ne tourne." }
    if ($info) { $info.serveur = $null; $sites[$nom] = $info; Ecrire-Sites $sites }
    exit 0
}

# --- lancer ------------------------------------------------------------------------------------------
if (-not $type) { "ÉCHEC : je ne sais pas lancer ce projet (ni public\index.php, ni index.html). Pour l'installer ou le comprendre : fiche installer-un-projet."; exit 1 }
if (Port-Ecoute $Port) {
    $t = Tester $Port $dossier
    if ((Verdict $t) -eq 'MARCHE') { $t; "DÉJÀ EN MARCHE : rien relancé."; if (-not $SansNavigateur) { Start-Process "http://127.0.0.1:$Port" }; exit 0 }
    "Le port $Port répond mal : j'arrête l'ancien serveur avant de relancer."
    & $MyInvocation.MyCommand.Path -Action arreter -Projet $dossier -Port $Port -DossierProjets $DossierProjets | Where-Object { $_ -notmatch '^PROJET' }
}
$lanceur = Join-Path $ici 'lancer-en-fond.ps1'
$portBase = Base-Donnees $dossier
if ($portBase -and -not (Port-Ecoute $portBase)) {
    $mariadb = Get-ChildItem 'C:\Program Files' -Directory -Filter 'MariaDB*' -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
    $exe = if ($mariadb) { Join-Path $mariadb.FullName 'bin\mariadbd.exe' } else { '' }
    $ini = if ($mariadb) { Join-Path $mariadb.FullName 'data\my.ini' } else { '' }
    if ($exe -and (Test-Path $exe) -and (Test-Path $ini)) {
        "BASE DE DONNÉES : je lance MariaDB (port $portBase)…"
        & $lanceur -Programme $exe -Arguments "--defaults-file=$ini" -Dossier $dossier -Attendre 8 | Where-Object { $_ -match '^(ÉTAT|ERREUR|PAS LANCÉ)' }
    } else { "BASE DE DONNÉES : le site attend une base MySQL/MariaDB sur le port $portBase, et je ne trouve pas MariaDB installé : la page risque une erreur." }
}
switch ($type) {
    'php' { $prog = 'php'; $args2 = "-S 127.0.0.1:$Port -t public `"$(Join-Path $ici 'routeur-php.php')`"" }
    'html' { $prog = 'python'; $args2 = "-m http.server $Port --bind 127.0.0.1" }
    'html-public' { $prog = 'python'; $args2 = "-m http.server $Port --bind 127.0.0.1 --directory public" }
}
$sortie = @(& $lanceur -Programme $prog -Arguments $args2 -Dossier $dossier -Attendre 4 2>&1 | ForEach-Object { "$_" })
$sortie | Where-Object { $_ -match '^(ÉTAT|ERREUR|PAS LANCÉ|PORTS)' }
$pidServeur = if (($sortie -join "`n") -match 'EN MARCHE \(PID (\d+)\)') { [int]$Matches[1] } else { 0 }
if (-not $pidServeur) { "ÉCHEC : le serveur du site ne s'est pas lancé."; $sortie | Select-Object -Last 8; exit 1 }
$sites[$nom] = [pscustomobject]@{ dossier = $dossier; port = $Port; serveur = $pidServeur; lance = (Get-Date -Format 's') }; Ecrire-Sites $sites
for ($i = 0; $i -lt 10 -and -not (Port-Ecoute $Port); $i++) { Start-Sleep -Milliseconds 500 }
$t = Tester $Port $dossier; $t
$v = Verdict $t
if ($v -eq 'MARCHE') {
    "LANCÉ ET VÉRIFIÉ : le site $nom marche sur http://127.0.0.1:$Port (page et ressources testées)."
    if (-not $SansNavigateur) { Start-Process "http://127.0.0.1:$Port"; "Ouvert dans le navigateur." }
    exit 0
}
"ÉCHEC : le serveur tourne, mais le site est $v. Lis le MESSAGE D'ERREUR et le JOURNAL ci-dessus : ils disent la cause (fiche installer-un-projet pour réparer)."
exit 1
