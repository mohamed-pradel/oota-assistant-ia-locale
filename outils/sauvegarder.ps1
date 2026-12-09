# Sauvegarder les dossiers de l'utilisateur (idée n°60, 21/11/2026) : Documents, Images, Bureau (et Vidéos, Musique, Téléchargements si nommés)
# vers un autre disque (clé USB, disque externe), avec robocopy ; et un point de restauration Windows.
#   sauvegarder.ps1 plan [dossiers=documents,images,bureau] [vers=E:]   -> disques disponibles, tailles, place libre (rien n'est copié)
#   sauvegarder.ps1 sauvegarder [dossiers=…] [vers=E:]                  -> copie (après l'accord), puis vérifie qu'il ne reste rien à copier
#   sauvegarder.ps1 point-restauration                                   -> point de restauration Windows (droits administrateur : une fenêtre s'ouvre)
# La copie va dans « <disque>\Sauvegarde oOTA\<nom du PC>\<dossier> ». Elle ne SUPPRIME jamais rien sur le disque de sauvegarde
# (pas de /MIR) : un fichier effacé sur le PC reste dans la sauvegarde. Une 2e sauvegarde ne recopie que ce qui a changé.
# Preuve (verdict_ok) : « FAIT : sauvegarde vérifiée » seulement si une 2e passe de robocopy (à blanc) ne trouve plus rien à copier.
param([string]$Action = 'plan', [Parameter(ValueFromRemainingArguments = $true)][string[]]$Reste)
$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$Action = $Action.ToLower().Trim() -replace 'é', 'e'
$p = @{ dossiers = ''; vers = ''; sources = '' }   # sources = chemins complets séparés par « ; » (tests)
foreach ($a in @($Reste)) { if ($a -match '^(dossiers|vers|sources)=(.*)$') { $p[$Matches[1]] = $Matches[2].Trim().Trim('"', "'") } elseif ($a -and -not $p.vers -and $a -match '^[A-Za-z]:') { $p.vers = $a } }
$u = $env:USERPROFILE
# Téléchargements : l'emplacement choisi dans Windows (il peut être sur un autre disque, ex. D:\Téléchargements depuis le 22/11/2026)
$dl = try { [Environment]::ExpandEnvironmentVariables((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -ErrorAction Stop).'{374DE290-123F-4565-9164-39C4925E467B}') } catch { '' }
if (-not $dl -or -not (Test-Path -LiteralPath $dl)) { $dl = "$u\Downloads" }
function Taille([double]$o) { if ($o -ge 1GB) { '{0:N1} Go' -f ($o / 1GB) } elseif ($o -ge 1MB) { '{0:N0} Mo' -f ($o / 1MB) } else { '{0:N0} Ko' -f [math]::Max(1, $o / 1KB) } }
$connus = [ordered]@{ 'documents' = "$u\Documents"; 'images' = "$u\Pictures"; 'bureau' = "$u\Desktop"; 'videos' = "$u\Videos"; 'musique' = "$u\Music"; 'telechargements' = $dl }
# dossiers déplacés (OneDrive, D:) : Windows connaît leur vraie place
if ($u -eq [Environment]::GetFolderPath('UserProfile')) { foreach ($k in @{ documents = 'MyDocuments'; images = 'MyPictures'; bureau = 'Desktop'; videos = 'MyVideos'; musique = 'MyMusic' }.GetEnumerator()) { $v = [Environment]::GetFolderPath($k.Value); if ($v) { $connus[$k.Key] = $v } } }
$alias = @{ 'photos' = 'images'; 'pictures' = 'images'; 'desktop' = 'bureau'; 'vidéos' = 'videos'; 'musiques' = 'musique'; 'music' = 'musique'; 'téléchargements' = 'telechargements'; 'downloads' = 'telechargements'; 'document' = 'documents'; 'image' = 'images' }

# ---------------- point de restauration (admin) ----------------
if ($Action -eq 'point-restauration') {
    $f = Join-Path $env:TEMP "oota_restauration_$PID.txt"; Remove-Item $f -ErrorAction SilentlyContinue
    $interne = "try { Enable-ComputerRestore -Drive 'C:\' -ErrorAction SilentlyContinue; Checkpoint-Computer -Description 'oOTA - avant changements' -RestorePointType MODIFY_SETTINGS -ErrorAction Stop; `$r = Get-ComputerRestorePoint | Sort-Object SequenceNumber | Select-Object -Last 1; 'OK|' + `$r.Description + '|' + `$r.ConvertToDateTime(`$r.CreationTime).ToString('dd/MM/yyyy HH:mm') | Set-Content '$f' -Encoding UTF8 } catch { 'ERREUR|' + `$_.Exception.Message | Set-Content '$f' -Encoding UTF8 }"
    "- (Windows demande la permission administrateur : une fenêtre s'est ouverte, il faut cliquer sur « Oui »)"
    $cmd = "try { Start-Process powershell -Verb RunAs -WindowStyle Hidden -ErrorAction Stop -ArgumentList '-NoProfile','-Command','$($interne -replace "'", "''")' } catch { exit 1 }"
    $lanceur = Start-Process powershell -WindowStyle Hidden -PassThru -ArgumentList @('-NoProfile', '-Command', $cmd)
    $limite = (Get-Date).AddSeconds(180); $refus = $false
    while ((Get-Date) -lt $limite -and -not (Test-Path $f)) { if ($lanceur.HasExited -and $lanceur.ExitCode -ne 0) { $refus = $true; break }; Start-Sleep -Milliseconds 500 }
    Start-Sleep -Milliseconds 500
    if ($refus) { "ÉCHEC : la permission administrateur a été refusée (« Non ») : pas de point de restauration."; exit 1 }
    if (-not (Test-Path $f)) { "ÉCHEC : personne n'a cliqué sur « Oui » en 3 minutes, ou Windows n'a pas répondu."; exit 1 }
    $r = (Get-Content -Raw -Encoding UTF8 $f).Trim(); Remove-Item $f -ErrorAction SilentlyContinue
    if ($r -match '^OK\|(.*)\|(.*)$') {
        if ($Matches[1] -match 'oOTA' -and ([datetime]::ParseExact($Matches[2], 'dd/MM/yyyy HH:mm', $null)) -gt (Get-Date).AddMinutes(-10)) { "FAIT : point de restauration créé et vérifié : « $($Matches[1]) » du $($Matches[2])." }
        else { "DÉJÀ FAIT AUJOURD'HUI : Windows n'en crée qu'un par 24 h ; le dernier est « $($Matches[1]) » du $($Matches[2]). Il sert de point de retour." }
    } else { "ÉCHEC : $($r -replace '^ERREUR\|', '') (la protection du système est peut-être désactivée : Paramètres > Système > Informations système > Protection du système)." ; exit 1 }
    exit 0
}
if ($Action -notin 'plan', 'sauvegarder') { "ERREUR : action inconnue « $Action » (plan, sauvegarder, point-restauration)"; exit 1 }

# ---------------- quels dossiers ----------------
$sources = [ordered]@{}
if ($p.sources) { foreach ($s in ($p.sources -split ';' | Where-Object { $_ })) { $sources[(Split-Path $s -Leaf)] = $s } }
else {
    $noms = if ($p.dossiers) { @($p.dossiers.ToLower() -split '[,;+ ]+|\bet\b' | Where-Object { $_ -and $_ -notin 'mes', 'les', 'le', 'la', 'dossiers', 'dossier' }) } else { @('documents', 'images', 'bureau') }
    if ('tout' -in $noms -or 'tous' -in $noms) { $noms = @('documents', 'images', 'bureau', 'videos', 'musique') }
    foreach ($n in $noms) { $k = if ($alias[$n]) { $alias[$n] } else { $n }; if ($connus[$k]) { $sources[$k] = $connus[$k] } elseif (Test-Path -LiteralPath $n -PathType Container) { $sources[(Split-Path $n -Leaf)] = $n } else { "ÉCHEC : dossier « $n » inconnu (documents, images, bureau, videos, musique, telechargements, ou un chemin complet)."; exit 1 } }
}

# ---------------- vers quel disque ----------------
$disques = @(Get-CimInstance Win32_LogicalDisk -ErrorAction SilentlyContinue | Where-Object { $_.DeviceID -ne $env:SystemDrive -and $_.DriveType -in 2, 3 -and $_.Size -gt 0 })
$dest = $p.vers
if ($dest -match '^[A-Za-z]:?\\?$') { $dest = $dest.Substring(0, 1).ToUpper() + ':\' }
if (-not $dest) {
    if (-not $disques.Count) {
        "AUCUN DISQUE DE SAUVEGARDE : il n'y a que le disque $env:SystemDrive. Une sauvegarde sur le même disque ne protège pas si le disque tombe en panne."
        "Branche une clé USB ou un disque dur externe, puis redemande-moi (je le verrai tout seul)."
        exit 0
    }
    $dest = ($disques | Sort-Object FreeSpace -Descending | Select-Object -First 1).DeviceID + '\'
}
if (-not (Test-Path -LiteralPath $dest)) { "ÉCHEC : la destination « $dest » n'existe pas (disque débranché ?)."; exit 1 }
$racineDest = if ($p.sources -or $dest -notmatch '^[A-Z]:\\$') { $dest } else { Join-Path $dest "Sauvegarde oOTA\$env:COMPUTERNAME" }
$memeDisque = (Split-Path -Qualifier ([IO.Path]::GetFullPath($dest))) -eq $env:SystemDrive

# robocopy « à blanc » (/L) : la liste de ce qui reste à copier, sans rien copier
$oem = [Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage)
function A-Copier([string]$src, [string]$dst) {
    $ancien = [Console]::OutputEncoding; try { [Console]::OutputEncoding = $oem } catch {}
    try { @(robocopy $src $dst /E /L /XX /XJ /FFT /R:0 /W:0 /NJH /NJS /NDL /NC /BYTES /FP /XF desktop.ini thumbs.db /XD '$RECYCLE.BIN' 'System Volume Information' | Where-Object { $_ -match '^\s*(\d+)\s+(\S.*)$' } | ForEach-Object { [pscustomobject]@{ octets = [int64]$Matches[1]; fichier = $Matches[2].Trim() } }) }
    finally { try { [Console]::OutputEncoding = $ancien } catch {} }
}

if ($Action -eq 'plan') {
    "PLAN (rien n'a été copié) :"
    if ($disques.Count) { "Disques de sauvegarde branchés : $(($disques | ForEach-Object { "$($_.DeviceID) $(if ($_.VolumeName) { "« $($_.VolumeName) » " })($(Taille $_.FreeSpace) libres sur $(Taille $_.Size))" }) -join ' ; ')" }
    $total = 0
    foreach ($k in $sources.Keys) {
        $l = @(A-Copier $sources[$k] (Join-Path $racineDest $k)); $o = ($l | Measure-Object octets -Sum).Sum; $total += $o
        "- $k ($($sources[$k])) : $($l.Count) fichier(s) à copier, $(Taille $o)"
    }
    $libre = try { [double](Get-PSDrive -Name $dest.Substring(0, 1)).Free } catch { 0 }
    "Destination : $racineDest ; à copier : $(Taille $total) ; place libre : $(Taille $libre)."
    if ($memeDisque) { "ATTENTION : la destination est sur le même disque que tes fichiers : ça ne protège pas d'une panne du disque." }
    if ($libre -and $total -gt $libre) { "PAS ASSEZ DE PLACE : il manque $(Taille ($total - $libre)) sur $dest." }
    "Rien n'est jamais supprimé sur le disque de sauvegarde ; une prochaine sauvegarde ne recopiera que ce qui a changé."
    exit 0
}

# ---------------- sauvegarder ----------------
$debut = Get-Date; $copies = 0; $octets = 0; $erreurs = @(); $restants = 0
foreach ($k in $sources.Keys) {
    $dst = Join-Path $racineDest $k
    $avant = @(A-Copier $sources[$k] $dst)
    $log = Join-Path $env:TEMP "oota_sauvegarde_$PID.log"
    robocopy $sources[$k] $dst /E /XJ /FFT /R:1 /W:1 /NP /NDL /NJH /XF desktop.ini thumbs.db /XD '$RECYCLE.BIN' 'System Volume Information' "/UNILOG:$log" | Out-Null
    $code = $LASTEXITCODE
    $journal = if (Test-Path $log) { Get-Content -LiteralPath $log -Encoding Unicode } else { @() }
    Remove-Item $log -ErrorAction SilentlyContinue
    $err = @($journal | Where-Object { $_ -match '(?i)\b(ERREUR|ERROR)\s+\d+' })
    $manque = @(A-Copier $sources[$k] $dst)
    $copies += ($avant.Count - $manque.Count); $octets += (($avant | Measure-Object octets -Sum).Sum - ($manque | Measure-Object octets -Sum).Sum); $restants += $manque.Count
    "- $k : $($avant.Count - $manque.Count) fichier(s) copié(s)$(if ($manque.Count) { ", $($manque.Count) PAS copié(s)" })$(if ($code -ge 8) { " (robocopy : code $code)" })"
    foreach ($r in $manque | Select-Object -First 3) { "    · pas copié : $($r.fichier) (ouvert par un programme ou accès refusé ?)" }
    if ($code -ge 8 -and -not $manque.Count) { $restants++ }   # source absente : rien à copier n'est pas une réussite
    $erreurs += $err
}
$duree = [math]::Round(((Get-Date) - $debut).TotalMinutes, 1)
if (-not $restants) { "FAIT : sauvegarde vérifiée dans $racineDest : $copies fichier(s) copié(s) ($(Taille $octets)) en $duree min ; une 2e vérification ne trouve plus rien à copier$(if ($memeDisque) { ' (attention : même disque que tes fichiers)' })." }
else { "ÉCHEC PARTIEL : $copies fichier(s) copié(s), mais $restants n'ont pas pu l'être (voir ci-dessus). Ferme les programmes qui les utilisent, puis redemande « sauvegarde » : seuls les manquants seront copiés." }
