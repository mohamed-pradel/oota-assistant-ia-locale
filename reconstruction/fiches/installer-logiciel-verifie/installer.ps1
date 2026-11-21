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

function Nettoyer($lignes) { $lignes | ForEach-Object { "$_" } | Where-Object { $_ -match '\w' -and $_ -notmatch '^[\s\-\\|/█▒■]+$' } }

if ($Rechercher) {
    $r = @(Nettoyer (winget search $Rechercher --source winget @commun 2>&1))
    $rien = ($r -join ' ') -match 'Aucun package|No package'
    if (-not $rien) { $r | Select-Object -First 12 }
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
    $infos = Nettoyer (winget show --id $id --exact @commun 2>&1)
    if (($infos -join ' ') -match 'Aucun package|No package') { "ÉCHEC : identifiant '$id' introuvable. Utilise -Rechercher d'abord."; exit 1 }
    $infos | Where-Object { $_ -match '^(Trouvé|Found|Version|Publisher|Éditeur|URL du programme|Installer Url|SHA256)' } | ForEach-Object { "  $_" }
    $log = Join-Path $journal ("{0}_{1}.log" -f ($id -replace '[^\w.-]', '_'), (Get-Date -Format 'yyyyMMdd_HHmmss'))
    $portee = if ($TousUtilisateurs) { '' } else { '--scope user' }
    # Tâche de fond : garde le PC éveillé, installe, et si la version "utilisateur" n'existe pas, réessaie sans --scope
    $script = @"
Add-Type -Namespace W -Name P -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint f);'
[void][W.P]::SetThreadExecutionState([uint32]2147483649)
"DEBUT `$(Get-Date)" | Out-File '$log' -Encoding utf8
winget install --id '$id' --exact $portee --silent --accept-package-agreements --accept-source-agreements --disable-interactivity *>> '$log'
if (`$LASTEXITCODE -ne 0 -and '$portee' -ne '') { "Nouvel essai sans --scope user (peut afficher une demande d'autorisation Windows)" | Out-File '$log' -Append -Encoding utf8
  winget install --id '$id' --exact --silent --accept-package-agreements --accept-source-agreements --disable-interactivity *>> '$log' }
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
    $c = Get-Content $dernier.FullName -Encoding UTF8 -ErrorAction SilentlyContinue
    $prog = ($c | Select-String '(\d+(,\d+)?\s*[MG]o\s*/\s*\d+(,\d+)?\s*[MG]o|\d+\s*%)' -AllMatches | Select-Object -Last 1).Matches | Select-Object -Last 1
    "Installation : $($dernier.BaseName)"
    if ($c -match '^FIN code=0') { "TERMINÉ : installé avec succès." }
    elseif ($c -match '^FIN code=') { "TERMINÉ AVEC ERREUR :"; Nettoyer ($c | Select-Object -Last 8) }
    else { "EN COURS... $(if ($prog) { "progression : $($prog.Value)" })"; Nettoyer ($c | Select-Object -Last 3) | Where-Object { $_ -notmatch '^\s*\d' } }
    exit 0
}

if ($Verifier) {
    $l = Nettoyer (winget list --id $Verifier --exact @commun 2>&1)
    if (($l -join ' ') -match [regex]::Escape($Verifier)) { "INSTALLÉ :"; $l | Select-Object -Last 2; exit 0 }
    # un NOM (« VLC ») au lieu d'un identifiant (« VideoLAN.VLC ») : recherche par nom parmi les logiciels installés
    $n = Nettoyer (winget list --name $Verifier @commun 2>&1)
    if (($n -join ' ') -match [regex]::Escape($Verifier) -and ($n -join ' ') -notmatch 'Aucun package|No installed package') { "INSTALLÉ (trouvé par son nom) :"; $n | Select-Object -Last 3 } else { "PAS INSTALLÉ : $Verifier" }
    exit 0
}

if ($Desinstaller) {
    Nettoyer (winget uninstall --id $Desinstaller --exact --silent @commun 2>&1) | Select-Object -Last 4
    # 20/11/2026 (point 1 : l'outil dit lui-même si c'est fait) : on vérifie que le logiciel n'est vraiment plus là
    $reste = Nettoyer (winget list --id $Desinstaller --exact @commun 2>&1)
    if (($reste -join ' ') -match [regex]::Escape($Desinstaller)) { "ÉCHEC : $Desinstaller est toujours installé (il faut peut-être les droits administrateur ou fermer le programme)."; exit 1 }
    "OK : $Desinstaller désinstallé, vérifié (winget ne le trouve plus)."
    exit 0
}

"Usage : -Rechercher ""nom""  |  -Installer ""Id""  |  -Etat  |  -Verifier ""Id""  |  -Desinstaller ""Id"""
