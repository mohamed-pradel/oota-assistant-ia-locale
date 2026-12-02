# Sauvegarde de la « mémoire » d'oOTA / Goose : config, fiches, scripts, journal.
# Usage :
#   sauvegarde.ps1                       -> crée une sauvegarde .zip (seulement si quelque chose a changé)
#   sauvegarde.ps1 -Liste                -> liste les sauvegardes
#   sauvegarde.ps1 -Restaurer <fichier.zip>   -> remet une ancienne version (sauvegarde l'état actuel avant)
# Garde les 30 dernières sauvegardes dans C:\Users\<utilisateur>\GooseBackups\auto
# Rafraîchit aussi la copie « reconstruction\ » du projet.
param([switch]$Liste, [string]$Restaurer, [switch]$Forcer)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem

$projet  = Split-Path $PSScriptRoot
$cfg     = "$env:APPDATA\Block\goose\config"
$skills  = "$env:USERPROFILE\.agents\skills"
$dest    = "$env:USERPROFILE\GooseBackups\auto"
New-Item -ItemType Directory -Force $dest | Out-Null

# Ce qui est sauvegardé : dossier dans le zip -> emplacement réel
$sources = [ordered]@{
    'goose-config' = $cfg
    'fiches'       = $skills
    'projet'       = $projet
}
$exclusProjet = '\\(reconstruction|conseil_logs|rapports)\\|\.lnk$'

function Fichiers-Source {
    Get-ChildItem $cfg -File -Force | Where-Object { $_.Name -in 'config.yaml', '.goosehints', 'permission.yaml' } | ForEach-Object { [pscustomobject]@{ zip = "goose-config\$($_.Name)"; chemin = $_.FullName } }
    Get-ChildItem $skills -File -Recurse -Force | ForEach-Object { [pscustomobject]@{ zip = 'fiches\' + $_.FullName.Substring($skills.Length + 1); chemin = $_.FullName } }
    Get-ChildItem $projet -File -Recurse -Force | Where-Object { $_.FullName -notmatch $exclusProjet } | ForEach-Object { [pscustomobject]@{ zip = 'projet\' + $_.FullName.Substring($projet.Length + 1); chemin = $_.FullName } }
}

if ($Liste) {
    Get-ChildItem $dest -Filter 'sauvegarde-*.zip' | Sort-Object Name -Descending | Select-Object Name, @{ n = 'Ko'; e = { [int]($_.Length / 1KB) } }, LastWriteTime | Format-Table -AutoSize
    return
}

if ($Restaurer) {
    $zip = $Restaurer; if (-not (Test-Path $zip)) { $zip = Join-Path $dest $Restaurer }
    if (-not (Test-Path $zip)) { throw "Sauvegarde introuvable : $Restaurer" }
    Write-Host "Sauvegarde de l'état actuel avant restauration..." -ForegroundColor Yellow
    & $PSCommandPath -Forcer
    $tmp = Join-Path $env:TEMP ('restauration_' + [guid]::NewGuid().ToString('N'))
    [IO.Compression.ZipFile]::ExtractToDirectory($zip, $tmp)
    foreach ($k in $sources.Keys) {
        $src = Join-Path $tmp $k
        if (Test-Path $src) { Copy-Item "$src\*" $sources[$k] -Recurse -Force; Write-Host "  remis : $($sources[$k])" }
    }
    Remove-Item $tmp -Recurse -Force
    Write-Host "Restauration terminée depuis $zip" -ForegroundColor Green
    return
}

# Lecture partagée : equipe.db reste ouverte par interface.py (Get-FileHash / Copy-Item échouaient)
function Empreinte-Partagee([string]$chemin) {
    $fs = [IO.File]::Open($chemin, 'Open', 'Read', 'ReadWrite, Delete')
    try { [BitConverter]::ToString([Security.Cryptography.SHA1]::Create().ComputeHash($fs)).Replace('-', '') } finally { $fs.Dispose() }
}
function Copier-Partage([string]$source, [string]$cible) {
    if ($source -match '\.db$') {
        # base SQLite ouverte : copie cohérente par l'API de sauvegarde de SQLite (inclut le journal -wal)
        & python -I -c "import sqlite3,sys; s=sqlite3.connect(sys.argv[1]); d=sqlite3.connect(sys.argv[2]); s.backup(d); d.close(); s.close()" $source $cible
        if ($LASTEXITCODE -eq 0) { return }
    }
    $in = [IO.File]::Open($source, 'Open', 'Read', 'ReadWrite, Delete')
    try { $out = [IO.File]::Create($cible); try { $in.CopyTo($out) } finally { $out.Dispose() } } finally { $in.Dispose() }
}

# 1. Empreinte de l'ensemble : on ne sauvegarde que si quelque chose a changé
$aCopier = @(Fichiers-Source | Where-Object { $_.chemin -notmatch '\.db-(wal|shm|journal)$' })   # inclus dans la copie SQLite du .db
$empreinte = ($aCopier | ForEach-Object { $_.zip + '=' + (Empreinte-Partagee $_.chemin) } | Sort-Object) -join "`n"
$empreinte = [BitConverter]::ToString([Security.Cryptography.SHA1]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($empreinte))).Replace('-', '')
$fEmpreinte = Join-Path $dest 'derniere-empreinte.txt'
if (-not $Forcer -and (Test-Path $fEmpreinte) -and (Get-Content $fEmpreinte -Raw).Trim() -eq $empreinte) {
    Write-Host "Rien n'a changé depuis la dernière sauvegarde." -ForegroundColor DarkGray
} else {
    $tmp = Join-Path $env:TEMP ('sauvegarde_' + [guid]::NewGuid().ToString('N'))
    foreach ($f in $aCopier) {
        $cible = Join-Path $tmp $f.zip
        New-Item -ItemType Directory -Force (Split-Path $cible) | Out-Null
        Copier-Partage $f.chemin $cible
    }
    $zip = Join-Path $dest ("sauvegarde-" + (Get-Date -Format 'yyyy-MM-dd_HHmm') + ".zip")
    if (Test-Path $zip) { Remove-Item $zip -Force }
    [IO.Compression.ZipFile]::CreateFromDirectory($tmp, $zip)
    Remove-Item $tmp -Recurse -Force
    Set-Content $fEmpreinte $empreinte -Encoding ASCII
    Write-Host "Sauvegarde créée : $zip ($($aCopier.Count) fichiers, $([int]((Get-Item $zip).Length / 1KB)) Ko)" -ForegroundColor Green
    # Garder les 30 plus récentes
    Get-ChildItem $dest -Filter 'sauvegarde-*.zip' | Sort-Object Name -Descending | Select-Object -Skip 30 | Remove-Item -Force
}

# 2. Rafraîchir la copie « reconstruction\ » (règle du JOURNAL_DU_PROJET.md)
$r = Join-Path $projet 'reconstruction'
New-Item -ItemType Directory -Force "$r\goose-config", "$r\fiches" | Out-Null
Copy-Item "$cfg\config.yaml", "$cfg\.goosehints", "$cfg\permission.yaml" "$r\goose-config\" -Force
Copy-Item "$skills\*" "$r\fiches\" -Recurse -Force
# scripts d'oOTA et de l'équipe (ajouté le 11/11/2026 : experts.json, outils.json, orthographe.cs, bac_a_sable.py…)
# 20/11/2026 : + installer.ps1, Installer-oOTA.cmd, shell-utf8.cs (la copie d'installer.ps1 datait du 15/11 : jamais rafraîchie)
Copy-Item (Join-Path $projet '*') $r -Include 'assistant.ps1', 'conseil.ps1', 'lancer.ps1', 'oota_identite.md', 'orthographe.cs', 'experts.json', 'outils.json', 'installer.ps1', 'Installer-oOTA.cmd', 'shell-utf8.cs' -Force
# 28/11/2026 (refonte de l'aiguillage) : assistant.ps1 charge des modules (modules\*.ps1) : sans eux, la copie ne démarre plus
New-Item -ItemType Directory -Force "$r\modules" | Out-Null
Get-ChildItem (Join-Path $projet 'modules\*') -File -Include '*.ps1' | Copy-Item -Destination "$r\modules\" -Force
New-Item -ItemType Directory -Force "$r\equipe" | Out-Null
Get-ChildItem (Join-Path $projet 'equipe\*') -File -Include '*.py', '*.json', '*.html', '*.ps1', '*.md' | Copy-Item -Destination "$r\equipe\" -Force
# outils d'oOTA (12/11/2026 : carte de la machine). La carte elle-même (connaissances\) n'est pas copiée : propre à ce PC, régénérée en 25 s.
New-Item -ItemType Directory -Force "$r\outils" | Out-Null
Get-ChildItem (Join-Path $projet 'outils\*') -File -Include '*.ps1', '*.py', '*.php' | Copy-Item -Destination "$r\outils\" -Force   # 20/11 : + .py / .php (catalogue-winget.py restait au 17/11)
# 16/11/2026 : voix (idée n°22), scripts d'amélioration (usage des fiches, échecs -> banc, banc-auto.json), commande oota-voix
New-Item -ItemType Directory -Force "$r\voix", "$r\amelioration", "$r\tests" | Out-Null
Get-ChildItem (Join-Path $projet 'tests\*') -File -Include '*.ps1', '*.py', '*.json' | Copy-Item -Destination "$r\tests\" -Force
Get-ChildItem (Join-Path $projet 'voix\*') -File -Include '*.py', '*.md' | Copy-Item -Destination "$r\voix\" -Force
Get-ChildItem (Join-Path $projet 'amelioration\*') -File -Include '*.ps1', '*.py', 'banc-*.json' | Copy-Item -Destination "$r\amelioration\" -Force
foreach ($c in 'oota.cmd', 'oota-voix.cmd') { $f = Join-Path $env:USERPROFILE ".local\bin\$c"; if (Test-Path $f) { Copy-Item $f $r -Force } }
