# ============================================================================
#  installer.ps1 : installer un logiciel depuis la source officielle (winget)
#  winget = installeur officiel de Microsoft : il vérifie l'empreinte SHA256 du fichier.
#
#  1) installer.ps1 -Rechercher "powertoys"        -> trouve l'identifiant officiel
#  2) installer.ps1 -Installer "Microsoft.PowerToys" -> lance l'installation EN ARRIÈRE-PLAN
#  3) installer.ps1 -Etat                          -> où en est l'installation ? (à relancer toutes les 30 s)
#     installer.ps1 -Verifier "Microsoft.PowerToys" -> est-il installé ? quelle version ?
#     installer.ps1 -Desinstaller "Id"             -> désinstaller
# ============================================================================
param([string]$Rechercher, [string]$Installer, [switch]$Etat, [string]$Verifier, [string]$Desinstaller, [switch]$TousUtilisateurs)

$journal = Join-Path $env:LOCALAPPDATA 'oota_installations'
New-Item -ItemType Directory -Force $journal | Out-Null
$commun = @('--accept-source-agreements', '--disable-interactivity')

# 22/11/2026 (test en vrai) : WinDirStat demandait « Autoriser cette application ? » (contrôle de compte Windows) : l'installation
# attendait un clic que personne ne voyait, « -Etat » répondait « EN COURS » pendant des heures, et la désinstallation suivante restait
# bloquée derrière (Windows fait une installation à la fois). La fenêtre d'autorisation (consent.exe) se voit : on le dit.
function Attente-Autorisation {
    $c = @(Get-Process consent -ErrorAction SilentlyContinue)
    if (-not $c.Count) { return '' }
    $t = ($c | Where-Object { $_.MainWindowTitle } | Select-Object -First 1).MainWindowTitle
    if ($t) { "« $t »" } else { "« Contrôle de compte d'utilisateur »" }
}
# tableau de « winget list » -> { Nom ; Id } (colonnes lues sur la ligne d'en-tête : « Nom  ID  Version »)
function Ids-Installes($lignes) {
    $l = @($lignes | ForEach-Object { "$_" }); $h = @($l | Where-Object { $_ -match '^\s*(Nom|Name)\s+ID\s+Version' })[0]
    if (-not $h) { return }
    $cId = $h.IndexOf('ID'); $cV = $h.IndexOf('Version'); $vu = $false
    foreach ($x in $l) {
        if ($x -eq $h) { $vu = $true; continue }
        if (-not $vu -or $x -match '^[\s\-]+$' -or $x.Length -le $cId) { continue }
        $id = $x.Substring($cId, [math]::Min($cV, $x.Length) - $cId).Trim() -replace '\s.*$', ''
        if ($id) { [pscustomobject]@{ Nom = $x.Substring(0, $cId).Trim(); Id = $id } }
    }
}
function Nettoyer($lignes) { $lignes | ForEach-Object { "$_" } | Where-Object { $_ -match '\w' -and $_ -notmatch '^[\s\-\\|/█▒■]+$' } }

if ($Rechercher) {
    $r = @(Nettoyer (winget search $Rechercher --source winget @commun 2>&1))
    $rien = ($r -join ' ') -match 'Aucun package|No package'
    # 28/11/2026 (essai en vrai : « quelle version de python est installée ? » -> « 3.15.2 », la version DISPONIBLE du lanceur ;
    # installée : 3.14.4). La liste du catalogue ne disait pas qu'elle n'est pas ce qui est installé : les deux sont dits séparément.
    $inst = @(Nettoyer (winget list $Rechercher @commun 2>&1)) | Where-Object { $_ -notmatch 'Aucun package|No installed package' }
    if ($inst.Count -ge 2) { "DÉJÀ INSTALLÉ SUR CE PC (colonne Version = version installée ; Disponible = mise à jour possible) :"; $inst | Select-Object -First 8; '' }
    else { "DÉJÀ INSTALLÉ SUR CE PC : rien qui s'appelle « $Rechercher »."; '' }
    if (-not $rien) { "CATALOGUE WINGET (versions qu'on PEUT télécharger, PAS ce qui est installé) :"; $r | Select-Object -First 12 }
    # 17/11/2026 : winget ne cherche que des NOMS (« un lecteur vidéo » -> rien). Pour un usage décrit en plusieurs mots, ou si
    # rien n'est trouvé, le catalogue winget d'oOTA (étiquettes + sens des 16 000 logiciels) propose des logiciels qui conviennent.
    $catalogue = Join-Path $env:USERPROFILE 'Desktop\All projects\Assistant oOTA\outils\catalogue-winget.py'
    $py = (Get-Command python -ErrorAction SilentlyContinue).Source
    if (($rien -or ($Rechercher.Trim() -split '\s+').Count -ge 2) -and $py -and (Test-Path $catalogue)) {
        $env:PYTHONIOENCODING = 'utf-8'
        ""; & $py -I $catalogue $Rechercher
        exit 0
    }
    if ($rien) { "Rien trouvé pour « $Rechercher ». Essaie un autre nom, ou décris l'usage (ex. « lecteur vidéo »)."; exit 0 }
    "`nÉtape suivante : installer.ps1 -Installer `"<Id>`" (choisis l'éditeur officiel)."
    exit 0
}

if ($Installer) {
    $id = $Installer
    # 16/11/2026 : « lance mon site oota-v2 » -> Goose a voulu installer PostgreSQL (il avait lu la valeur par défaut de .env), alors que
    # le projet utilise MariaDB, déjà installé. Sous Goose, on n'installe que ce que l'utilisateur a nommé ou ce que le repérage dit MANQUER.
    if ($env:OOTA_DANS_GOOSE -eq '1' -and $env:OOTA_DEMANDE) {
        $generiques = 'server', 'serveur', 'app', 'cli', 'desktop', 'microsoft', 'community', 'edition', 'portable', 'stable', 'preview', 'x64', 'x86', 'win'
        $mots = @(($id -split '[.\-_ ]+') | Where-Object { $_.Length -ge 3 -and $_ -notmatch '^\d+$' -and $_.ToLower() -notin $generiques } | ForEach-Object { $_.ToLower() })
        $ou = ("$env:OOTA_DEMANDE $env:OOTA_MANQUE").ToLower() -replace '[^a-z0-9]', ' '
        if ($mots -and -not @($mots | Where-Object { $ou -match "\b$([regex]::Escape($_))" }).Count) {
            "REFUSÉ : ni la demande de l'utilisateur ni le repérage du projet (ligne MANQUE) ne demandent « $id ». Installer un logiciel en plus ne règle pas une erreur : relis le repérage (pc__inspecter_projet, lignes MANQUE et CONFIGURATION) pour savoir ce qui manque vraiment, ou demande à l'utilisateur s'il veut ce logiciel."
            exit 1
        }
    }
    # 23/11/2026 (test en vrai, n°208) : « installe obsidian » alors qu'il l'était déjà : winget répondait « aucune version plus récente »
    # (code -1978335189), compté comme un échec, puis Goose 4 min. Un logiciel déjà installé n'est pas réinstallé : on le dit.
    $deja = @(Nettoyer (winget list --id $id --exact @commun 2>&1))
    if (($deja -join ' ') -match [regex]::Escape($id) -and ($deja -join ' ') -notmatch 'Aucun package|No installed package') {
        "DÉJÀ INSTALLÉ : $id est déjà sur le PC (rien à faire) : $((@($deja | Select-Object -Last 1) -join ' ') -replace '\s+',' ')"; exit 0
    }
    $infos = Nettoyer (winget show --id $id --exact @commun 2>&1)
    if (($infos -join ' ') -match 'Aucun package|No package') { "ÉCHEC : identifiant '$id' introuvable. Utilise -Rechercher d'abord."; exit 1 }
    $infos | Where-Object { $_ -match '^(Trouvé|Found|Version|Publisher|Éditeur|URL du programme|Installer Url|SHA256)' } | ForEach-Object { "  $_" }
    $log = Join-Path $journal ("{0}_{1}.log" -f ($id -replace '[^\w.-]', '_'), (Get-Date -Format 'yyyyMMdd_HHmmss'))
    $portee = if ($TousUtilisateurs) { '' } else { '--scope user' }
    # Tâche de fond : garde le PC éveillé, installe, et si la version "utilisateur" n'existe pas, réessaie sans --scope
    $script = @"
Add-Type -Namespace W -Name P -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint f);'
[void][W.P]::SetThreadExecutionState([uint32]2147483649)
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
"DEBUT `$(Get-Date)" | Out-File '$log' -Encoding utf8
winget install --id '$id' --exact $portee --silent --accept-package-agreements --accept-source-agreements --disable-interactivity 2>&1 | Out-File '$log' -Append -Encoding utf8
if (`$LASTEXITCODE -ne 0 -and '$portee' -ne '') { "Nouvel essai sans --scope user (peut afficher une demande d'autorisation Windows)" | Out-File '$log' -Append -Encoding utf8
  winget install --id '$id' --exact --silent --accept-package-agreements --accept-source-agreements --disable-interactivity 2>&1 | Out-File '$log' -Append -Encoding utf8 }
"FIN code=`$LASTEXITCODE `$(Get-Date)" | Out-File '$log' -Append -Encoding utf8
[void][W.P]::SetThreadExecutionState([uint32]2147483648)
"@
    $ps1 = "$log.ps1"; [IO.File]::WriteAllText($ps1, $script, (New-Object Text.UTF8Encoding $true))
    Start-Process powershell -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$ps1`"" -WindowStyle Hidden
    "OK : installation de $id lancée en arrière-plan (elle peut durer plusieurs minutes)."
    "Suivi : installer.ps1 -Etat   (relance toutes les 30 secondes jusqu'à « TERMINÉ »)"
    exit 0
}

if ($Etat) {
    $dernier = Get-ChildItem $journal -Filter *.log -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $dernier) { "Aucune installation lancée."; exit 0 }
    # 22/11/2026 : « *>> » ajoutait la sortie de winget en UTF-16 dans un journal UTF-8 : « FIN code=… » commençait par un octet nul,
    # n'était jamais reconnu, et -Etat disait « EN COURS » pour toujours. Les vieux journaux sont lus en enlevant ces octets.
    $c = @(Get-Content $dernier.FullName -Encoding UTF8 -ErrorAction SilentlyContinue | ForEach-Object { ($_ -replace "[\x00﻿]", '').Trim() } | Where-Object { $_ })
    $prog = ($c | Select-String '(\d+(,\d+)?\s*[MG]o\s*/\s*\d+(,\d+)?\s*[MG]o|\d+\s*%)' -AllMatches | Select-Object -Last 1).Matches | Select-Object -Last 1
    "Installation : $($dernier.BaseName)"
    if ($c -match '^FIN code=0') { "TERMINÉ : installé avec succès." }
    elseif ($c -match '^FIN code=-1978335189') { "TERMINÉ : déjà installé, et c'est la dernière version (winget : aucune version plus récente)." }   # n°208
    elseif ($c -match '^FIN code=(1223|-2147023673)\b' -or (($c -match '^FIN code=') -and ($c -join ' ') -match '(?i)0x800704c7|annul\w* par l.utilisateur|cancel+ed by the user')) { "EN ATTENTE DE L'UTILISATEUR : rien n'a été installé : Windows a demandé l'autorisation (droits administrateur) et la fenêtre a été refusée ou fermée. Pour installer, redemande-le et clique Oui dans la fenêtre « Autoriser cette application à apporter des modifications ? »." }   # 09/12 (point 5)
    elseif ($c -match '^FIN code=') { "TERMINÉ AVEC ERREUR :"; Nettoyer ($c | Select-Object -Last 8) }
    elseif (($a = Attente-Autorisation) -and (($c -match 'Nouvel essai sans --scope') -or @(($dernier.BaseName -replace '_\d{8}_\d{6}$', '') -split '[.\-_ ]+' | Where-Object { $_.Length -ge 4 -and $a -match [regex]::Escape($_) }).Count)) {
        # la fenêtre nomme CE logiciel (ou cette installation a dû redemander les droits) : sinon, c'est celle d'une autre installation
        "EN ATTENTE DE L'UTILISATEUR : Windows affiche la fenêtre $a. L'installation ne continue que s'il clique Oui (Non = annuler). Dis-le-lui, et dis-lui de te redemander « c'est installé ? » après son clic : tu ne peux pas le voir toute seule, ne promets pas de suivre."
    }
    else { "EN COURS... $(if ($prog) { "progression : $($prog.Value)" })"; Nettoyer ($c | Select-Object -Last 3) | Where-Object { $_ -notmatch '^\s*\d' } }
    exit 0
}

if ($Verifier) {
    $l = Nettoyer (winget list --id $Verifier --exact @commun 2>&1)
    if (($l -join ' ') -match [regex]::Escape($Verifier)) { "INSTALLÉ : $((@($l | Select-Object -Last 1) -join ' ') -replace '\s+',' ')"; exit 0 }
    # un NOM (« VLC ») au lieu d'un identifiant (« VideoLAN.VLC ») : recherche par nom parmi les logiciels installés
    $n = Nettoyer (winget list --name $Verifier @commun 2>&1)
    if (($n -join ' ') -match [regex]::Escape($Verifier) -and ($n -join ' ') -notmatch 'Aucun package|No installed package') { "INSTALLÉ (trouvé par son nom) : $((@($n | Select-Object -Last 1) -join ' ') -replace '\s+',' ')" } else { "PAS INSTALLÉ : $Verifier" }
    exit 0
}

if ($Desinstaller) {
    # pas un ÉCHEC de l'outil (rien à corriger, Goose n'y peut rien) : c'est à l'utilisateur de cliquer
    if ($a = Attente-Autorisation) { "EN ATTENTE DE L'UTILISATEUR : rien n'a été désinstallé, car Windows affiche déjà la fenêtre $a (une autre installation attend un clic). Dis-lui de cliquer Oui ou Non dans cette fenêtre, puis de te redemander la désinstallation."; exit 0 }
    # 23/11/2026 (test en vrai, n°193) : « -Desinstaller obsidian » (un NOM, pas l'identifiant) : winget ne trouvait rien à
    # désinstaller, puis rien non plus à la vérification, et l'outil disait « désinstallé, vérifié » alors qu'Obsidian était toujours
    # là. Une preuve « il n'y est plus » ne vaut que s'il y était AVANT : on retrouve d'abord le logiciel installé et son identifiant.
    $avant = @(Nettoyer (winget list --id $Desinstaller --exact @commun 2>&1))
    if (-not (($avant -join ' ') -match [regex]::Escape($Desinstaller))) {
        $ids = @(Ids-Installes (winget list --name $Desinstaller @commun 2>&1))
        if (-not $ids.Count) { $ids = @(Ids-Installes (winget list $Desinstaller @commun 2>&1)) }
        if ($ids.Count -eq 0) { "PAS INSTALLÉ : aucun logiciel installé ne correspond à « $Desinstaller » : rien n'a été désinstallé. Vérifie le nom avec -Verifier."; exit 1 }
        if ($ids.Count -gt 1) { "PLUSIEURS LOGICIELS correspondent à « $Desinstaller » : $(($ids | ForEach-Object { "$($_.Nom) ($($_.Id))" }) -join ' ; '). Rien n'a été désinstallé : demande lequel."; exit 1 }
        "(« $Desinstaller » = $($ids[0].Nom), identifiant $($ids[0].Id))"
        $Desinstaller = $ids[0].Id
    }
    $sortieW = @(Nettoyer (winget uninstall --id $Desinstaller --exact --silent @commun 2>&1)); $codeW = $LASTEXITCODE
    $sortieW | Select-Object -Last 4
    # 09/12/2026 (2e essai en vrai, point 5) : la fenêtre « Autoriser cette application ? » a été refusée ou fermée (0x800704c7 = 1223,
    # « opération annulée par l'utilisateur ») ; l'outil disait « ÉCHEC », Goose tournait 203 s puis finissait sans message. Ce n'est pas
    # une panne : c'est le choix de l'utilisateur dans la fenêtre de Windows, on le lui dit (oOTA rapporte « EN ATTENTE DE L'UTILISATEUR »).
    if ($codeW -in 1223, -2147023673 -or ($sortieW -join ' ') -match '(?i)0x800704c7|annul\w* par l.utilisateur|cancel+ed by the user') {
        "EN ATTENTE DE L'UTILISATEUR : rien n'a été désinstallé : Windows a demandé l'autorisation (droits administrateur) et la fenêtre a été refusée ou fermée. Pour désinstaller $Desinstaller, redemande-le et clique Oui dans la fenêtre « Autoriser cette application à apporter des modifications ? »."; exit 0
    }
    # 20/11/2026 (point 1 : l'outil dit lui-même si c'est fait) : on vérifie que le logiciel n'est vraiment plus là
    $reste = Nettoyer (winget list --id $Desinstaller --exact @commun 2>&1)
    # 23/11/2026 (test en vrai, n°209) : « Désinstallé avec succès », puis aussitôt « ÉCHEC : toujours installé » : le désinstalleur
    # d'Obsidian finit en arrière-plan quelques secondes après winget. On revérifie pendant 40 s avant de conclure à un échec.
    for ($k = 0; $k -lt 8 -and (($reste -join ' ') -match [regex]::Escape($Desinstaller)); $k++) { Start-Sleep 5; $reste = Nettoyer (winget list --id $Desinstaller --exact @commun 2>&1) }
    if (($reste -join ' ') -match [regex]::Escape($Desinstaller)) { "ÉCHEC : $Desinstaller est toujours installé (il faut peut-être les droits administrateur ou fermer le programme)."; exit 1 }
    "OK : $Desinstaller désinstallé, vérifié (winget ne le trouve plus)."
    exit 0
}

"Usage : -Rechercher ""nom""  |  -Installer ""Id""  |  -Etat  |  -Verifier ""Id""  |  -Desinstaller ""Id"""
