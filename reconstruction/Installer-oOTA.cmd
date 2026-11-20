@echo off
rem Installer-oOTA.cmd : installe oOTA (assistant IA 100 % local) sur un PC Windows 10 / 11, sans droits d'administrateur.
rem Il suffit de telecharger CE SEUL fichier puis de double-cliquer dessus : il telecharge oOTA depuis GitHub,
rem installe tout (Python, Goose, Ollama, modeles d'IA ~15 Go) et cree le raccourci oOTA sur le Bureau.
rem Si oOTA est deja installee, il la met a jour.
rem Windows peut afficher « Windows a protege votre ordinateur » : cliquer « Informations complementaires » puis « Executer quand meme ».
chcp 65001 >nul
set "OOTA_CMD=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$t = [IO.File]::ReadAllText($env:OOTA_CMD, [Text.Encoding]::UTF8); $i = $t.IndexOf('#' + '#DEBUT-POWERSHELL'); Invoke-Expression $t.Substring($i)"
echo.
if not defined OOTA_SANS_PAUSE pause
exit /b

##DEBUT-POWERSHELL
# Partie PowerShell (lue et lancée par les lignes ci-dessus)
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$depotId = '1455250706'   # numéro du dépôt GitHub d'oOTA
$api = "https://api.github.com/repositories/$depotId"
$entetes = @{ 'User-Agent' = 'oOTA-installation'; Accept = 'application/vnd.github+json' }
function Titre($t) { Write-Host "`n=== $t ===" -ForegroundColor Cyan }
function Arreter($t) { Write-Host "`nARRÊT : $t" -ForegroundColor Red; Write-Host "Journal de l'installation : $env:LOCALAPPDATA\oOTA\installation-telechargement.log"; try { Stop-Transcript | Out-Null } catch {}; exit 1 }

# Journal de l'installation : à envoyer si quelque chose rate (%LOCALAPPDATA%\oOTA\installation-telechargement.log)
$journal = Join-Path $env:LOCALAPPDATA 'oOTA\installation-telechargement.log'
New-Item -ItemType Directory -Force (Split-Path $journal) | Out-Null
try { Start-Transcript -Path $journal -Force | Out-Null } catch {}

Write-Host "Installation d'oOTA, l'assistante IA 100 % locale" -ForegroundColor Green
Write-Host "Durée : de 20 min à 1 h selon la connexion (~20 Go de modèles d'IA). Laisse cette fenêtre ouverte."

# --- 0. Ce PC peut-il faire tourner oOTA ? (avant de télécharger quoi que ce soit) ----------------------
# Le détail (carte graphique, place, etc.) est vérifié ensuite par installer.ps1 ; ici, seulement ce qui rend oOTA impossible.
$os = Get-CimInstance Win32_OperatingSystem; $build = [int]$os.BuildNumber
$ram = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
if (-not [Environment]::Is64BitOperatingSystem) { Arreter "Windows 32 bits : oOTA a besoin de Windows 10 ou 11 en 64 bits." }
if ($build -lt 17763) { Arreter "Windows trop ancien ($($os.Caption), version $build) : il faut Windows 10 version 1809 ou plus récente." }
if ("$env:PROCESSOR_ARCHITECTURE $env:PROCESSOR_ARCHITEW6432" -match 'ARM' -and $build -lt 22000) { Arreter "processeur ARM sous Windows 10 : oOTA ne peut pas y tourner (il faut Windows 11)." }
if ($ram -lt 8) { Arreter "seulement $ram Go de mémoire vive : il en faut au moins 8 (16 conseillés)." }
if ((Get-ExecutionPolicy -Scope MachinePolicy) -in 'AllSigned', 'Restricted') { Arreter "les scripts PowerShell sont interdits par l'administrateur de ce PC (PC d'entreprise ou d'école ?)." }
Write-Host "  OK  $($os.Caption), $ram Go de mémoire" -ForegroundColor Green

$bureau = [Environment]::GetFolderPath('Desktop')
$dest = Join-Path $bureau 'All projects\Assistant oOTA'

# --- Déjà installée : mise à jour ----------------------------------------------------------------------
if (Test-Path (Join-Path $dest 'assistant.ps1')) {
    Titre "oOTA est déjà installée ($dest) : mise à jour"
    if (Test-Path (Join-Path $dest 'outils\mettre-a-jour.ps1')) {
        & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $dest 'outils\mettre-a-jour.ps1') -Action Installer
        exit $LASTEXITCODE
    }
    Write-Host "Ancienne version sans outil de mise à jour : je réinstalle par-dessus (tes données sont gardées)."
}

# --- 1. Accès au dépôt -----------------------------------------------------------------------------------
Titre '1. Recherche de la dernière version sur GitHub'
$dernier = $null
try { $dernier = Invoke-RestMethod "$api/commits/main" -Headers $entetes -TimeoutSec 30 } catch {
    $code = 0; try { $code = [int]$_.Exception.Response.StatusCode } catch {}
    if ($code -ne 404 -and $code -ne 401 -and $code -ne 403) { Arreter "GitHub ne répond pas ($($_.Exception.Message)). Vérifie la connexion Internet et relance." }
}
if (-not $dernier) {
    # Dépôt privé : il faut un compte GitHub invité. On utilise l'outil officiel de GitHub (gh), installé sans droits d'administrateur.
    Write-Host "Le dépôt d'oOTA est privé : il faut te connecter avec ton compte GitHub (invité sur le dépôt)." -ForegroundColor Yellow
    $binGh = Join-Path $env:LOCALAPPDATA 'Programs\GitHubCLI\bin'
    $env:Path += ";$binGh"
    $gh = (Get-Command gh -ErrorAction SilentlyContinue).Source
    if (-not $gh) {
        Write-Host "Installation de l'outil GitHub (gh), empreinte SHA256 vérifiée…"
        $rel = Invoke-RestMethod 'https://api.github.com/repos/cli/cli/releases/latest' -Headers $entetes -TimeoutSec 30
        $actif = @($rel.assets | Where-Object { $_.name -match '_windows_amd64\.zip$' })[0]
        $tmpGh = Join-Path $env:TEMP ("oota-gh-" + (Get-Date -Format 'yyyyMMddHHmmss')); New-Item -ItemType Directory -Force $tmpGh | Out-Null
        Invoke-WebRequest $actif.browser_download_url -OutFile "$tmpGh\gh.zip" -UseBasicParsing
        $attendu = ([string]$actif.digest) -replace '^sha256:', ''
        if ($attendu -and (Get-FileHash "$tmpGh\gh.zip" -Algorithm SHA256).Hash -ne $attendu.ToUpper()) { Arreter "empreinte de gh différente de celle publiée par GitHub : fichier refusé." }
        Expand-Archive "$tmpGh\gh.zip" (Join-Path $env:LOCALAPPDATA 'Programs\GitHubCLI') -Force
        $gh = Join-Path $binGh 'gh.exe'
        $p = [Environment]::GetEnvironmentVariable('Path', 'User'); if ((("$p") -split ';') -notcontains $binGh) { [Environment]::SetEnvironmentVariable('Path', ("$p;$binGh").TrimStart(';'), 'User') }
    }
    & $gh auth status 2>$null | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Connexion à GitHub : un code va s'afficher, puis ton navigateur s'ouvre. Colle le code et valide." -ForegroundColor Yellow
        & $gh auth login --hostname github.com --git-protocol https --web
        if ($LASTEXITCODE -ne 0) { Arreter "connexion à GitHub non faite. Relance ce fichier pour réessayer." }
    }
    $entetes.Authorization = "Bearer $((& $gh auth token | Out-String).Trim())"
    try { $dernier = Invoke-RestMethod "$api/commits/main" -Headers $entetes -TimeoutSec 30 }
    catch { Arreter "ton compte GitHub n'a pas accès au dépôt d'oOTA : demande au propriétaire de t'inviter, accepte l'invitation, puis relance ce fichier." }
}
$sha = [string]$dernier.sha
Write-Host "  Dernière version : $($sha.Substring(0, 7)) du $(([datetime]$dernier.commit.committer.date).ToString('dd/MM/yyyy'))"

# --- 2. Téléchargement -----------------------------------------------------------------------------------
Titre "2. Téléchargement d'oOTA"
$tmp = Join-Path $env:TEMP ("oota-installation-" + (Get-Date -Format 'yyyyMMddHHmmss'))
New-Item -ItemType Directory -Force "$tmp\x" | Out-Null
try { Invoke-WebRequest "$api/zipball/$sha" -Headers $entetes -OutFile "$tmp\oota.zip" -UseBasicParsing -TimeoutSec 600 }
catch { Arreter "téléchargement impossible ($($_.Exception.Message)). Relance ce fichier." }
Expand-Archive "$tmp\oota.zip" "$tmp\x" -Force
$racine = @(Get-ChildItem "$tmp\x" -Directory)[0].FullName
if (-not (Test-Path "$racine\installer.ps1")) { Arreter "le fichier téléchargé n'est pas oOTA (installer.ps1 absent)." }

# --- 3. Copie dans le dossier d'oOTA ---------------------------------------------------------------------
Titre "3. Copie dans $dest"
New-Item -ItemType Directory -Force $dest | Out-Null
foreach ($f in Get-ChildItem $racine -Recurse -File -Force) {
    $cible = Join-Path $dest $f.FullName.Substring($racine.Length + 1)
    New-Item -ItemType Directory -Force (Split-Path $cible) | Out-Null
    Copy-Item -LiteralPath $f.FullName -Destination $cible -Force
}
Write-Host "  OK  fichiers copiés" -ForegroundColor Green

# --- 4. Installation (Python, Goose, Ollama, modèles, raccourci) -----------------------------------------
Titre '4. Installation des logiciels et des modèles (le plus long)'
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $dest 'installer.ps1')
if ($LASTEXITCODE -ne 0) { Arreter "l'installation s'est arrêtée (voir le message ci-dessus). Tu peux relancer ce fichier : ce qui est déjà installé est gardé." }
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $dest 'outils\mettre-a-jour.ps1') -Action Noter -Sha $sha | Out-Null
try { Remove-Item $tmp -Recurse -Force } catch {}

Write-Host "`noOTA est installée !" -ForegroundColor Green
Write-Host "  1. Double-clique sur « oOTA » sur le Bureau, puis pose ta question."
Write-Host "  2. Pour avoir les nouveautés plus tard, dis-lui simplement : « mets-toi à jour »."
