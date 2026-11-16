# Active des extensions PHP (intl, gd, fileinfo…), même quand le php.ini est protégé (C:\Program Files), et VÉRIFIE avec php -m.
# Pourquoi (16/11/2026, installation d'oOTA-v2) : pendant 3 tours, Goose a écrit 6 php.ini différents (chemins relatifs, mauvais dossier,
# PHPRC = « . », essai d'élévation administrateur) sans jamais réussir : l'étape demande 5 actions exactes de suite, trop pour le 4B.
# Méthode : php.ini modifiable -> sauvegarde (.bak) puis activation dedans. Protégé -> copie dans %LOCALAPPDATA%\oOTA\php\php.ini
# (extension_dir en chemin complet), et PHPRC enregistré pour l'utilisateur vers ce dossier (PHP lit alors cette copie partout).
# Usage : php-extensions.ps1 -Activer "intl,gd,fileinfo"      (ou -Lister pour voir l'état sans rien changer)
param([string]$Activer = '', [switch]$Lister)
$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

$php = (Get-Command php -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
if (-not $php) { Write-Output "ERREUR : PHP n'est pas installé (ou pas dans le PATH). Installe-le avec la fiche installer-logiciel-verifie."; exit 1 }
$dossierPhp = Split-Path $php
function Ini-Charge { (((& $php --ini 2>$null) -join "`n") -replace '(?s).*Loaded Configuration File:\s*([^\r\n]+).*', '$1').Trim() }
function Modules { @(& $php -m 2>$null | ForEach-Object { $_.Trim().ToLower() } | Where-Object { $_ -and $_ -notmatch '^\[' }) }
function Peut-Ecrire([string]$f) { try { $s = [IO.File]::Open($f, 'Open', 'ReadWrite'); $s.Close(); $true } catch { $false } }

$voulues = @($Activer -split '[,;\s]+' | Where-Object { $_ } | ForEach-Object { $_.Trim().ToLower() -replace '^php_', '' -replace '\.dll$', '' })
$avant = Modules
$ini = Ini-Charge
Write-Output "PHP : $php"
Write-Output "PHP LIT : $(if ($ini -and $ini -ne '(none)') { $ini } else { 'aucun php.ini' })$(if ($env:PHPRC) { "   (PHPRC = $env:PHPRC)" })"
if ($Lister -or -not $voulues) {
    Write-Output "EXTENSIONS ACTIVES : $($avant -join ', ')"
    exit 0
}
$manquantes = @($voulues | Where-Object { $_ -notin $avant })
if (-not $manquantes) { Write-Output "DÉJÀ ACTIVES : $($voulues -join ', ') (rien à changer)"; exit 0 }

# 1) Le fichier à modifier : le php.ini lu s'il est modifiable, sinon une copie à oOTA
$copie = Join-Path $env:LOCALAPPDATA 'oOTA\php\php.ini'
if ($ini -and $ini -ne '(none)' -and (Test-Path $ini) -and (Peut-Ecrire $ini) -and $ini -ne $copie) {
    $cible = $ini
    Copy-Item $ini "$ini.bak-oota" -Force
    Write-Output "MÉTHODE : php.ini modifiable, sauvegarde faite : $ini.bak-oota"
} else {
    $source = if ($ini -and $ini -ne '(none)' -and (Test-Path $ini)) { $ini } elseif (Test-Path (Join-Path $dossierPhp 'php.ini')) { Join-Path $dossierPhp 'php.ini' } elseif (Test-Path (Join-Path $dossierPhp 'php.ini-development')) { Join-Path $dossierPhp 'php.ini-development' } else { '' }
    New-Item -ItemType Directory -Force (Split-Path $copie) | Out-Null
    if ($source -and $source -ne $copie) { Copy-Item $source $copie -Force } elseif (-not (Test-Path $copie)) { Set-Content $copie "[PHP]" -Encoding ascii }
    $cible = $copie
    Write-Output "MÉTHODE : php.ini protégé (pas de droits administrateur) -> copie modifiable : $copie (faite à partir de $(if ($source) { $source } else { 'rien' }))"
}

# 2) extension_dir en chemin complet (un chemin relatif dépend du dossier où PHP est lancé)
$texte = [IO.File]::ReadAllText($cible)
$extDir = Join-Path $dossierPhp 'ext'
$texte = [regex]::Replace($texte, '(?m)^\s*;?\s*extension_dir\s*=.*$', '', 'IgnoreCase')
$texte = "extension_dir = `"$extDir`"`r`n" + $texte.TrimStart()
if ($texte -notmatch '(?m)^\s*\[PHP\]') { $texte = "[PHP]`r`n" + $texte }
else { $texte = $texte -replace '^(extension_dir = "[^"]+")\r?\n', '' ; $texte = [regex]::Replace($texte, '(?m)^(\s*\[PHP\]\s*)$', "`$1`r`nextension_dir = `"$extDir`"", 1) }

# 3) activer chaque extension : décommenter la ligne si elle existe, sinon l'ajouter
$absentes = @()
foreach ($e in $manquantes) {
    if (-not (Test-Path (Join-Path $extDir "php_$e.dll"))) { $absentes += $e; continue }
    $motif = "(?m)^\s*;\s*extension\s*=\s*(php_)?$([regex]::Escape($e))(\.dll)?\s*$"
    if ($texte -match "(?m)^\s*extension\s*=\s*(php_)?$([regex]::Escape($e))(\.dll)?\s*$") { continue }
    if ($texte -match $motif) { $texte = [regex]::Replace($texte, $motif, "extension=$e", 1) } else { $texte = $texte.TrimEnd() + "`r`nextension=$e`r`n" }
}
[IO.File]::WriteAllText($cible, $texte)

# 4) PHPRC enregistré pour l'utilisateur quand on travaille sur la copie (et pour la suite de cette commande)
if ($cible -eq $copie) {
    $dossierCopie = Split-Path $copie
    [Environment]::SetEnvironmentVariable('PHPRC', $dossierCopie, 'User')
    $env:PHPRC = $dossierCopie
    Write-Output "PHPRC enregistré pour l'utilisateur : $dossierCopie (PHP lira cette copie dans toutes les nouvelles commandes et fenêtres)"
}

# 5) vérification réelle
$apres = Modules
$ok = @($voulues | Where-Object { $_ -in $apres }); $ko = @($voulues | Where-Object { $_ -notin $apres })
Write-Output "PHP LIT MAINTENANT : $(Ini-Charge)"
Write-Output "VÉRIFIÉ AVEC php -m : actives = $(if ($ok) { $ok -join ', ' } else { 'aucune' })$(if ($ko) { " ; PAS actives = $($ko -join ', ')" })"
if ($absentes) { Write-Output "FICHIER ABSENT dans $extDir pour : $($absentes -join ', ') (il faut le télécharger pour la même version de PHP)" }
if ($ko) { $err = (& $php -m 2>&1 | Where-Object { $_ -match '(?i)warning|unable|startup' } | Select-Object -First 3) -join ' | '; if ($err) { Write-Output "MESSAGE DE PHP : $err" } }
$serveurs = @(Get-CimInstance Win32_Process -Filter "Name = 'php.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match '\s-S\s' })
if ($serveurs -and $ok) { Write-Output "À FAIRE : ces serveurs PHP tournaient AVANT le changement et gardent l'ancien réglage : arrête-les puis relance-les (pc__lancer_en_fond) :"; $serveurs | ForEach-Object { "  PID $($_.ProcessId) : $(([string]$_.CommandLine -replace '\s+', ' ').Trim())" } }
