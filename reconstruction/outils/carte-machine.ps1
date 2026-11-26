# carte-machine.ps1 : oOTA découvre la machine (LECTURE SEULE, rien n'est modifié sur le PC).
# Écrit Assistant oOTA\connaissances\carte_machine.md (lisible, une ligne par élément, à fouiller avec Select-String)
#   et carte_machine.json (les mêmes données, structurées).
# Contient : matériel, Windows, programmes installés + comment les lancer, raccourcis (menu Démarrer, Bureau,
#   barre des tâches), applications du menu Démarrer (AppID), pages ms-settings:, panneaux classiques, dossiers
#   importants et leur taille, lecteurs, démarrage, imprimantes, périphériques, réseau, navigateurs, applications par défaut.
# Jamais : contenu de fichier personnel, mot de passe (Wi-Fi compris), adresse mail, historique de navigation.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File "<projet>\outils\carte-machine.ps1" [-SansTailles]
#   -SansTailles : ne mesure pas la taille des dossiers (plus rapide : ~20 s au lieu de 1 à 3 min).
# Créé le 11/11/2026 (nuit) pour la tâche A de PLAN_NUIT.md.
param([switch]$SansTailles, [string]$Sortie)

$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$projet = Split-Path $PSScriptRoot
if (-not $Sortie) { $Sortie = Join-Path $projet 'connaissances' }
New-Item -ItemType Directory -Force $Sortie | Out-Null
$chrono = [Diagnostics.Stopwatch]::StartNew()
function Etape([string]$t) { Write-Host ("  [{0,5:N1} s] {1}" -f $chrono.Elapsed.TotalSeconds, $t) -ForegroundColor DarkGray }
function Go([double]$o) { if ($o -ge 1GB) { "{0:N1} Go" -f ($o / 1GB) } elseif ($o -ge 1MB) { "{0:N0} Mo" -f ($o / 1MB) } else { "{0:N0} Ko" -f ($o / 1KB) } }
function Sans-Accents([string]$t) {
    $t = [regex]::Replace("$t", '[\uD800-\uDFFF]', '')   # caractère Unicode cassé dans un nom de programme : Normalize plantait
    try { $n = $t.Normalize([Text.NormalizationForm]::FormD) } catch { return ($t -replace '[^ -~ -ɏ]', '') }
    -join ($n.ToCharArray() | Where-Object { [Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne 'NonSpacingMark' })
}
# nom simplifié pour rapprocher un programme de son entrée du menu Démarrer : « GIMP 2.10.36 (x64) » -> « gimp »
function Simplifier([string]$t) {
    $t = (Sans-Accents $t).ToLower()
    $t = $t -replace '\(.*?\)', ' ' -replace '\b(x64|x86|64-bit|32-bit|64 bits|32 bits|version|edition|for windows|pour windows)\b', ' '
    $t = $t -replace '\bv?\d+([.,]\d+)*\b', ' ' -replace '[^a-z0-9+#]+', ' '
    return ($t -replace '\s+', ' ').Trim()
}

# Catégories (pour « quels logiciels j'ai pour retoucher des photos ? »). Ordre = priorité.
$categories = [ordered]@{
    'composants système (pas à lancer)' = 'visual c\+\+ .*redistributable|desktop runtime|\.net (framework|runtime)|update health|maintenance service|subsystem for linux update|vigem|directx|uninstall only|webview2 runtime|fb plugin'
    'IA locale et assistants'       = 'ollama|\bgoose\b|lm studio|\bjan\b|gpt4all|claude|copilot|chatgpt'
    'développement et programmation'= 'visual studio|\bvs ?code\b|python|^git\b|\bgit (for|bash|extensions|lfs)|github|node\.?js|\bjava\b|\bjdk\b|android studio|intellij|pycharm|sublime|notepad\+\+|docker|\bwsl\b|subsystem for linux|powershell|terminal|cursor|laragon|xampp|wamp|mysql|postgres|sqlite|\bdb browser|composer|web server for'
    'sécurité, VPN et mots de passe'= 'defender|securite windows|avast|\bavg\b|kaspersky|norton|malwarebytes|bitdefender|\beset\b|mcafee|\bvpn\b|tunnelbear|proton|keepass|bitwarden|1password'
    'dessin, tablette graphique et 3D' = 'bamboo|wacom|webtablet|affinity designer|illustrator|inkscape|blender|sketchup|fusion 360|autocad|freecad|\bcura\b|prusa|tinkercad|xp-pen|huion'
    'retouche photo et images'      = 'gimp|photoshop|lightroom|paint\.?net|krita|affinity photo|irfanview|xnview|darktable|rawtherapee|canva|faststone|photopea|digikam|picasa|clip studio|photoscape|illustrator|corel|\bpaint\b|photos|camera|snipping|capture d.ecran|outil capture|sharex|greenshot|lightshot|pixlr|luminar|capture one'
    'vidéo'                         = '\bvlc\b|premiere|davinci|resolve|shotcut|openshot|kdenlive|handbrake|\bobs\b|clipchamp|capcut|vegas|filmora|mpc-|potplayer|films|movies|media player|lecteur multimedia|avidemux|kmplayer|camtasia|bandicam|streamlabs|after effects|prime video|netflix|disney|youtube'
    'musique et audio'              = 'spotify|audacity|itunes|deezer|foobar|fl studio|ableton|reaper|winamp|musicbee|groove|\baudio\b|realtek audio|dolby|voicemeeter|nahimic|enregistreur vocal|sound recorder'
    'bureautique et documents'      = 'office|\bword\b|excel|powerpoint|outlook|onenote|libreoffice|openoffice|onlyoffice|\bwps\b|acrobat|\bpdf\b|foxit|sumatra|bloc-notes|notepad(?!\+\+)|wordpad|notion|obsidian|evernote|calibre|ebook|liseuse|anki|xmind|to do|pense-betes|calendrier|\bdocs\b|feuilles de calcul|presentations|power automate'
    'navigateur internet'           = 'chrome|firefox|\bedge\b|opera|brave|vivaldi|tor browser|chromium'
    'jeux'                          = 'steam|epic games|\bxbox\b|\bgog\b|ubisoft|\bea app\b|\borigin\b|battle\.net|riot|minecraft|tlauncher|\bhalo\b|\bgame|\bjeu|rockstar|playnite|itch\b|spacewar|simcity|no man.s sky|solitaire|bluestacks'
    'communication'                 = 'discord|whatsapp|teams|zoom|skype|telegram|signal|messenger|slack|thunderbird|\bmail\b|courrier|outlook'
    'compression et archives'       = '7-zip|winrar|winzip|peazip|nanazip|bandizip'
    'téléphone'                     = '\badb\b|platform-tools|phone link|mobile connecte|lien avec (votre|le) t|samsung|smart switch|scrcpy|apple mobile|copytrans|itunes'
    'cloud et stockage en ligne'    = 'onedrive|dropbox|google drive|\bmega\b|icloud'
    'téléchargement'                = 'qbittorrent|utorrent|bittorrent|jdownloader|internet download|free download'
    'pilotes et outils du fabricant'= 'nvidia|\bamd\b|radeon|\bintel\b|realtek|\bhp\b|lenovo|\bdell\b|asus|\bmsi\b|synaptics|elan|driver|pilote|firmware|bios|logitech|gaming mouse|souris|bonjour'
    'utilitaires système'           = 'powertoys|ccleaner|cpu-z|gpu-z|hwmonitor|crystaldisk|treesize|windirstat|everything|revo|rufus|etcher|teamviewer|anydesk|assistance rapide|winget|calculatrice|calculator|horloge|alarm|gestionnaire|parametres|settings|panneau de configuration|explorateur|invite de commandes|cmd|registre|moniteur|nettoyage|defragment|ventoy|autoruns|process explorer|sysinternals|sauvegarde windows|palette de commandes|microsoft store|obtenir de l.aide|astuces|prise en main|hub de commentaires|meteo|cartes|news'
}
function Categorie([string]$nom, [string]$editeur = '') {
    # le NOM d'abord ; l'éditeur seulement s'il ne dit rien (sinon « Gmail », publié par « Google\Chrome », devenait un navigateur)
    $t = (Sans-Accents $nom).ToLower()
    foreach ($k in $categories.Keys) { if ($t -match $categories[$k]) { return $k } }
    if ($editeur -match '(?i)\\Chrome$|\\Edge$') { return 'application web (raccourci de navigateur)' }
    $t = (Sans-Accents $editeur).ToLower()
    if ($t) { foreach ($k in $categories.Keys) { if ($t -match $categories[$k]) { return $k } } }
    return 'autre'
}

$carte = [ordered]@{ genere_le = (Get-Date).ToString('s'); genere_par = 'outils\carte-machine.ps1 (lecture seule)' }

# ------------------------------------------------------------------ 1. Matériel
Etape 'matériel'
$cs = Get-CimInstance Win32_ComputerSystem
$bios = Get-CimInstance Win32_BIOS
$cpu = @(Get-CimInstance Win32_Processor)
$os = Get-CimInstance Win32_OperatingSystem
$barrettes = @(Get-CimInstance Win32_PhysicalMemory | ForEach-Object { [ordered]@{ taille = Go $_.Capacity; vitesse_mhz = $_.Speed; fabricant = "$($_.Manufacturer)".Trim(); emplacement = $_.DeviceLocator } })
$emplRam = (Get-CimInstance Win32_PhysicalMemoryArray | Measure-Object MemoryDevices -Sum).Sum
# VRAM : AdapterRAM plafonne à 4 Go, la vraie valeur est dans le registre (qwMemorySize)
$vram = @{}
Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}' -ErrorAction SilentlyContinue | ForEach-Object {
    $p = Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue
    if ($p.DriverDesc -and $p.'HardwareInformation.qwMemorySize') { $vram[$p.DriverDesc] = [double]$p.'HardwareInformation.qwMemorySize' }
}
$gpus = @(Get-CimInstance Win32_VideoController | ForEach-Object {
    $mem = if ($vram.ContainsKey($_.Name)) { $vram[$_.Name] } else { [double]$_.AdapterRAM }
    [ordered]@{ nom = $_.Name; memoire = $(if ($mem -gt 0) { Go $mem } else { 'inconnue' }); pilote = $_.DriverVersion; date_pilote = $(if ($_.DriverDate) { $_.DriverDate.ToString('dd/MM/yyyy') });
                resolution = $(if ($_.CurrentHorizontalResolution) { "$($_.CurrentHorizontalResolution) x $($_.CurrentVerticalResolution) à $($_.CurrentRefreshRate) Hz" }) } })
$disques = @()
try { $disques = @(Get-PhysicalDisk -ErrorAction Stop | ForEach-Object { [ordered]@{ nom = $_.FriendlyName; type = "$($_.MediaType)"; bus = "$($_.BusType)"; taille = Go $_.Size; sante = "$($_.HealthStatus)" } }) }
catch { $disques = @(Get-CimInstance Win32_DiskDrive | ForEach-Object { [ordered]@{ nom = $_.Model; type = $_.MediaType; bus = $_.InterfaceType; taille = Go $_.Size; sante = $_.Status } }) }
$ecrans = @()
try {
    $ids = @(Get-CimInstance -Namespace root/wmi WmiMonitorID -ErrorAction Stop)
    $tailles = @{}; Get-CimInstance -Namespace root/wmi WmiMonitorBasicDisplayParams -ErrorAction SilentlyContinue | ForEach-Object { $tailles[$_.InstanceName] = $_ }
    foreach ($m in $ids) {
        $nom = -join ($m.UserFriendlyName | Where-Object { $_ } | ForEach-Object { [char]$_ })
        $fab = -join ($m.ManufacturerName | Where-Object { $_ } | ForEach-Object { [char]$_ })
        $t = $tailles[$m.InstanceName]; $pouces = $null
        if ($t -and $t.MaxHorizontalImageSize) { $pouces = [math]::Round([math]::Sqrt([math]::Pow($t.MaxHorizontalImageSize, 2) + [math]::Pow($t.MaxVerticalImageSize, 2)) / 2.54, 1) }
        $ecrans += [ordered]@{ nom = $(if ($nom) { $nom } else { 'écran intégré' }); fabricant = $fab; diagonale_pouces = $pouces }
    }
} catch {}
try {
    Add-Type -AssemblyName System.Windows.Forms
    $i = 0; foreach ($s in [Windows.Forms.Screen]::AllScreens) {
        $txt = "$($s.Bounds.Width) x $($s.Bounds.Height)$(if ($s.Primary) { ' (principal)' })"
        if ($i -lt $ecrans.Count) { $ecrans[$i].affichage = $txt } else { $ecrans += [ordered]@{ nom = "écran $($i + 1)"; affichage = $txt } }
        $i++
    }
} catch {}
$batterie = $null
$b = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue | Select-Object -First 1
if ($b) {
    $batterie = [ordered]@{ charge_pct = $b.EstimatedChargeRemaining; nom = $b.Name }
    try {
        $plein = (Get-CimInstance -Namespace root/wmi BatteryFullChargedCapacity -ErrorAction Stop | Select-Object -First 1).FullChargedCapacity
        $neuf = (Get-CimInstance -Namespace root/wmi BatteryStaticData -ErrorAction Stop | Select-Object -First 1).DesignedCapacity
        if ($plein -and $neuf) { $batterie.sante_pct = [math]::Round(100 * $plein / $neuf); $batterie.capacite = "$plein mWh sur $neuf mWh d'origine" }
    } catch {}
}
$carte.materiel = [ordered]@{
    fabricant = "$($cs.Manufacturer)".Trim(); modele = "$($cs.Model)".Trim(); type = $(if ($b) { 'portable' } else { 'fixe (ou batterie non vue)' })
    bios = "$($bios.SMBIOSBIOSVersion) ($(if ($bios.ReleaseDate) { $bios.ReleaseDate.ToString('dd/MM/yyyy') }))"
    processeur = @($cpu | ForEach-Object { [ordered]@{ nom = "$($_.Name)".Trim(); coeurs = $_.NumberOfCores; threads = $_.NumberOfLogicalProcessors; frequence_mhz = $_.MaxClockSpeed } })
    ram_totale = Go $cs.TotalPhysicalMemory; ram_emplacements = $emplRam; ram_barrettes = $barrettes
    cartes_graphiques = $gpus; disques = $disques; ecrans = $ecrans; batterie = $batterie
}

# ------------------------------------------------------------------ 2. Windows
Etape 'Windows'
$cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
$carte.windows = [ordered]@{
    edition = $os.Caption; version = $cv.DisplayVersion; build = "$($os.BuildNumber).$($cv.UBR)"; architecture = $os.OSArchitecture
    installe_le = $os.InstallDate.ToString('dd/MM/yyyy'); dernier_demarrage = $os.LastBootUpTime.ToString('dd/MM/yyyy HH:mm')
    langue_affichage = (Get-UICulture).Name; format_regional = (Get-Culture).Name; fuseau = (Get-TimeZone).DisplayName
    nom_du_pc = $env:COMPUTERNAME; compte_windows = $env:USERNAME; powershell = $PSVersionTable.PSVersion.ToString()
}

# ------------------------------------------------------------------ 3. Applications du menu Démarrer (Get-StartApps)
Etape 'applications du menu Démarrer'
$startApps = @(Get-StartApps | Where-Object { $_.Name -and $_.AppID })
$apps = @(foreach ($a in $startApps) {
    $store = $a.AppID -match '![\w.]+$'
    [ordered]@{ nom = $a.Name; appid = $a.AppID; store = $store; categorie = (Categorie $a.Name); lancer = "Start-Process `"shell:AppsFolder\$($a.AppID)`"" }
})
$parSimple = @{}
foreach ($a in $apps) { $k = Simplifier $a.nom; if ($k -and -not $parSimple.ContainsKey($k)) { $parSimple[$k] = $a } }

# ------------------------------------------------------------------ 4. Programmes installés (registre « Désinstaller »)
Etape 'programmes installés'
$appPaths = @{}
foreach ($r in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths') {
    Get-ChildItem $r -ErrorAction SilentlyContinue | ForEach-Object { $v = (Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue).'(default)'; if ($v) { $appPaths[$_.PSChildName.ToLower()] = $v.Trim('"') } }
}
$brut = Get-ItemProperty 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName -and $_.SystemComponent -ne 1 -and -not $_.ParentKeyName -and $_.ReleaseType -notmatch 'Update|Hotfix' -and $_.DisplayName -notmatch '^(Mise à jour|Update for|Security Update|Microsoft Visual C\+\+ 20\d\d .*(Additional|Minimum) Runtime)' }
$vus = @{}
$programmes = @(foreach ($p in ($brut | Sort-Object DisplayName)) {
    $cle = "$($p.DisplayName)|$($p.DisplayVersion)"; if ($vus[$cle]) { continue }; $vus[$cle] = 1
    $lancer = ''; $exe = ''
    # 1) une entrée du menu Démarrer au même nom (le plus sûr)
    $s = Simplifier $p.DisplayName
    $app = $null
    if ($s) {
        $app = $parSimple[$s]
        if (-not $app -and $s.Length -ge 4) { $app = $apps | Where-Object { $k = Simplifier $_.nom; $k.Length -ge 4 -and ($k.StartsWith($s) -or $s.StartsWith($k)) -and $_.nom -notmatch '(?i)d[eé]sinstall|uninstall|manual|aide|help|readme|lisez|documentation|site web|website' } | Select-Object -First 1 }
    }
    if ($app) { $lancer = $app.lancer }
    # 2) l'icône du programme est souvent son exécutable principal
    if ($p.DisplayIcon) {
        $ic = ($p.DisplayIcon -replace ',\s*-?\d+$', '').Trim('"', ' ')
        if ($ic -match '\.exe$' -and $ic -notmatch '(?i)unins|uninst|setup|install|update' -and (Test-Path -LiteralPath $ic)) { $exe = $ic }
    }
    if (-not $lancer -and $exe) { $lancer = "Start-Process `"$exe`"" }
    [ordered]@{ nom = $p.DisplayName; version = $p.DisplayVersion; editeur = $p.Publisher; dossier = $p.InstallLocation; exe = $exe
                categorie = (Categorie $p.DisplayName $p.Publisher); lancer = $(if ($lancer) { $lancer } else { 'pas de lanceur trouvé (voir les raccourcis ou le dossier)' }) }
})
$carte.programmes = $programmes
$carte.applications_menu_demarrer = $apps
$carte.app_paths = $appPaths

# ------------------------------------------------------------------ 5. Raccourcis (.lnk / .url) et leurs cibles
Etape 'raccourcis'
$wsh = New-Object -ComObject WScript.Shell   # CreateShortcut LIT le raccourci (rien n'est écrit sans .Save())
$lieux = [ordered]@{
    'menu Démarrer (utilisateur)'      = [Environment]::GetFolderPath('Programs')
    'menu Démarrer (tous)'             = [Environment]::GetFolderPath('CommonPrograms')
    'Bureau'                           = [Environment]::GetFolderPath('Desktop')
    'Bureau public'                    = [Environment]::GetFolderPath('CommonDesktopDirectory')
    'barre des tâches (épinglés)'      = Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar'
}
$raccourcis = @(foreach ($lieu in $lieux.Keys) {
    $d = $lieux[$lieu]; if (-not $d -or -not (Test-Path -LiteralPath $d)) { continue }
    # Piège PowerShell 5.1 : « -Recurse -Depth 0 » fouille TOUT le Bureau (des minutes) -> pas de -Recurse pour le Bureau et la barre
    $fichiersR = if ($lieu -match 'Bureau|barre') { Get-ChildItem -LiteralPath $d -File -ErrorAction SilentlyContinue } else { Get-ChildItem -LiteralPath $d -Recurse -Depth 6 -File -ErrorAction SilentlyContinue }
    $fichiersR | Where-Object { $_.Extension -in '.lnk', '.url' } | ForEach-Object {
        $cible = ''; $args2 = ''
        try {
            if ($_.Extension -eq '.lnk') { $l = $wsh.CreateShortcut($_.FullName); $cible = $l.TargetPath; $args2 = $l.Arguments }
            else { $cible = ((Get-Content -LiteralPath $_.FullName -ErrorAction Stop | Where-Object { $_ -match '^URL=' } | Select-Object -First 1) -replace '^URL=', '') }
        } catch {}
        if ($args2.Length -gt 120) { $args2 = $args2.Substring(0, 120) + '…' }
        [ordered]@{ nom = $_.BaseName; lieu = $lieu; raccourci = $_.FullName; cible = $cible; arguments = $args2; categorie = (Categorie $_.BaseName); lancer = "Start-Process `"$($_.FullName)`"" }
    }
})
$carte.raccourcis = $raccourcis
try { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($wsh) } catch {}

# ------------------------------------------------------------------ 6. Pages de Paramètres (ms-settings:) et panneaux classiques
Etape 'pages de Paramètres et panneaux'
$pages = [ordered]@{
    'Système' = [ordered]@{ 'écran, luminosité, résolution, mise à l''échelle' = 'display'; 'éclairage nocturne' = 'nightlight'; 'son' = 'sound'; 'périphériques audio' = 'sound-devices'; 'mélangeur de volume' = 'apps-volume'; 'notifications' = 'notifications'; 'assistant de concentration / ne pas déranger' = 'quiethours'; 'alimentation et mise en veille' = 'powersleep'; 'batterie, économiseur' = 'batterysaver'; 'stockage, assistant de stockage' = 'storagesense'; 'multitâche, ancrage des fenêtres' = 'multitasking'; 'presse-papiers' = 'clipboard'; 'projection sur ce PC' = 'project'; 'bureau à distance' = 'remotedesktop'; 'résolution des problèmes' = 'troubleshoot'; 'récupération, réinitialiser le PC' = 'recovery'; 'activation de Windows' = 'activation'; 'informations système (nom du PC, caractéristiques)' = 'about' }
    'Bluetooth et appareils' = [ordered]@{ 'Bluetooth' = 'bluetooth'; 'appareils connectés' = 'connecteddevices'; 'imprimantes et scanners' = 'printers'; 'souris' = 'mousetouchpad'; 'pavé tactile' = 'devices-touchpad'; 'saisie, clavier' = 'typing'; 'stylet et Windows Ink' = 'pen'; 'exécution automatique' = 'autoplay'; 'USB' = 'usb'; 'caméras' = 'camera'; 'appareils mobiles / téléphone' = 'mobile-devices' }
    'Réseau et Internet' = [ordered]@{ 'état du réseau' = 'network-status'; 'Wi-Fi' = 'network-wifi'; 'réseaux Wi-Fi connus' = 'network-wifisettings'; 'Ethernet (câble)' = 'network-ethernet'; 'VPN' = 'network-vpn'; 'point d''accès mobile' = 'network-mobilehotspot'; 'mode avion' = 'network-airplanemode'; 'proxy' = 'network-proxy'; 'consommation de données' = 'datausage'; 'paramètres réseau avancés' = 'network-advancedsettings' }
    'Personnalisation' = [ordered]@{ 'personnalisation' = 'personalization'; 'arrière-plan / fond d''écran' = 'personalization-background'; 'couleurs, mode sombre ou clair' = 'colors'; 'écran de verrouillage' = 'lockscreen'; 'thèmes' = 'themes'; 'menu Démarrer' = 'personalization-start'; 'barre des tâches' = 'taskbar'; 'polices' = 'fonts'; 'saisie de texte, clavier tactile' = 'personalization-textinput' }
    'Applications' = [ordered]@{ 'applications installées (désinstaller)' = 'appsfeatures'; 'applications par défaut' = 'defaultapps'; 'fonctionnalités facultatives' = 'optionalfeatures'; 'applications au démarrage' = 'startupapps'; 'cartes hors connexion' = 'maps'; 'applications pour sites web' = 'appsforwebsites'; 'lecture vidéo' = 'videoplayback' }
    'Comptes' = [ordered]@{ 'tes informations' = 'yourinfo'; 'e-mail et comptes' = 'emailandaccounts'; 'options de connexion (code PIN, Windows Hello)' = 'signinoptions'; 'accès professionnel ou scolaire' = 'workplace'; 'autres utilisateurs / famille' = 'otherusers'; 'sauvegarde Windows' = 'backup' }
    'Heure et langue' = [ordered]@{ 'date et heure, fuseau horaire' = 'dateandtime'; 'langue et région' = 'regionlanguage'; 'format régional' = 'regionformatting'; 'clavier, disposition' = 'keyboard'; 'voix' = 'speech' }
    'Jeux' = [ordered]@{ 'Xbox Game Bar' = 'gaming-gamebar'; 'mode jeu' = 'gaming-gamemode'; 'captures de jeu' = 'gaming-gamedvr' }
    'Accessibilité' = [ordered]@{ 'taille du texte' = 'easeofaccess-display'; 'pointeur de souris' = 'easeofaccess-mousepointer'; 'curseur de texte' = 'easeofaccess-cursor'; 'loupe' = 'easeofaccess-magnifier'; 'filtres de couleur' = 'easeofaccess-colorfilter'; 'thèmes de contraste' = 'easeofaccess-highcontrast'; 'narrateur' = 'easeofaccess-narrator'; 'audio (mono)' = 'easeofaccess-audio'; 'sous-titres' = 'easeofaccess-closedcaptioning'; 'reconnaissance vocale' = 'easeofaccess-speechrecognition'; 'clavier (touches rémanentes)' = 'easeofaccess-keyboard'; 'souris avec le pavé numérique' = 'easeofaccess-mouse' }
    'Confidentialité et sécurité' = [ordered]@{ 'Sécurité Windows (antivirus)' = 'windowsdefender'; 'localiser mon appareil' = 'findmydevice'; 'confidentialité (général)' = 'privacy-general'; 'localisation' = 'privacy-location'; 'accès à la caméra' = 'privacy-webcam'; 'accès au micro' = 'privacy-microphone'; 'notifications des applications' = 'privacy-notifications'; 'historique des activités' = 'privacy-activityhistory'; 'diagnostics et commentaires' = 'privacy-feedback' }
    'Windows Update' = [ordered]@{ 'Windows Update' = 'windowsupdate'; 'historique des mises à jour' = 'windowsupdate-history'; 'options avancées' = 'windowsupdate-options'; 'heures d''activité, redémarrage' = 'windowsupdate-restartoptions'; 'programme Windows Insider' = 'windowsinsider'; 'optimisation de la distribution' = 'delivery-optimization' }
}
$carte.pages_parametres = @(foreach ($th in $pages.Keys) { foreach ($n in $pages[$th].Keys) { [ordered]@{ theme = $th; page = $n; uri = "ms-settings:$($pages[$th][$n])"; lancer = "Start-Process `"ms-settings:$($pages[$th][$n])`"" } } })
$sys32 = [Environment]::GetFolderPath('System')
$panneaux = [ordered]@{
    'Panneau de configuration' = 'control.exe'; 'connexions réseau (cartes réseau)' = 'ncpa.cpl'; 'programmes et fonctionnalités (ancien)' = 'appwiz.cpl'; 'son (ancien panneau)' = 'mmsys.cpl'; 'options d''alimentation' = 'powercfg.cpl'
    'propriétés système (variables d''environnement, nom du PC)' = 'sysdm.cpl'; 'souris (ancien panneau)' = 'main.cpl'; 'options Internet' = 'inetcpl.cpl'; 'pare-feu Windows' = 'firewall.cpl'; 'date et heure (ancien)' = 'timedate.cpl'; 'région (ancien)' = 'intl.cpl'; 'manettes de jeu' = 'joy.cpl'
    'gestionnaire de périphériques' = 'devmgmt.msc'; 'gestion des disques' = 'diskmgmt.msc'; 'services' = 'services.msc'; 'observateur d''événements' = 'eventvwr.msc'; 'planificateur de tâches' = 'taskschd.msc'; 'gestion de l''ordinateur' = 'compmgmt.msc'; 'stratégie de groupe locale' = 'gpedit.msc'; 'analyseur de performances' = 'perfmon.msc'
    'gestionnaire des tâches' = 'taskmgr.exe'; 'moniteur de ressources' = 'resmon.exe'; 'informations système (détaillé)' = 'msinfo32.exe'; 'nettoyage de disque' = 'cleanmgr.exe'; 'éditeur du registre (ouvrir seulement)' = 'regedit.exe'; 'connexion bureau à distance' = 'mstsc.exe'
    'calculatrice' = 'calc.exe'; 'bloc-notes' = 'notepad.exe'; 'Paint' = 'mspaint.exe'; 'outil Capture d''écran' = 'SnippingTool.exe'; 'clavier visuel' = 'osk.exe'; 'loupe' = 'magnify.exe'; 'table des caractères' = 'charmap.exe'; 'invite de commandes' = 'cmd.exe'; 'explorateur de fichiers' = 'explorer.exe'; 'diagnostic DirectX (carte graphique)' = 'dxdiag.exe'
}
$carte.panneaux_classiques = @(foreach ($n in $panneaux.Keys) {
    $f = $panneaux[$n]
    $present = (Test-Path (Join-Path $sys32 $f)) -or (Test-Path (Join-Path $env:WINDIR $f)) -or [bool](Get-Command $f -ErrorAction SilentlyContinue)
    [ordered]@{ nom = $n; fichier = $f; present = $present; lancer = "Start-Process `"$f`"" }
})

# ------------------------------------------------------------------ 7. Dossiers importants et lecteurs
Etape $(if ($SansTailles) { 'dossiers (sans les tailles)' } else { 'dossiers et leur taille (peut prendre 1 à 3 min)' })
$usf = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -ErrorAction SilentlyContinue
$dl = if ($usf.'{374DE290-123F-4565-9164-39C4925E467B}') { [Environment]::ExpandEnvironmentVariables($usf.'{374DE290-123F-4565-9164-39C4925E467B}') } else { Join-Path $env:USERPROFILE 'Downloads' }
$dossiers = [ordered]@{
    'Bureau' = [Environment]::GetFolderPath('Desktop'); 'Documents' = [Environment]::GetFolderPath('MyDocuments'); 'Téléchargements' = $dl
    'Images' = [Environment]::GetFolderPath('MyPictures'); 'Musique' = [Environment]::GetFolderPath('MyMusic'); 'Vidéos' = [Environment]::GetFolderPath('MyVideos')
    'OneDrive' = $env:OneDrive; 'Dossier utilisateur' = $env:USERPROFILE; 'AppData Roaming' = $env:APPDATA; 'AppData Local' = $env:LOCALAPPDATA; 'Temp' = $env:TEMP
    'Programmes (64 bits)' = $env:ProgramFiles; 'Programmes (32 bits)' = ${env:ProgramFiles(x86)}; 'Corbeille' = 'shell:RecycleBinFolder'
    'Projet oOTA' = $projet; 'Fiches de Goose' = Join-Path $env:USERPROFILE '.agents\skills'; 'Modèles Ollama' = Join-Path $env:USERPROFILE '.ollama\models'
}
$sansTaille = 'Dossier utilisateur|AppData|Programmes|Corbeille|Temp'   # trop gros ou sans intérêt à mesurer à chaque fois
$carte.dossiers = @(foreach ($n in $dossiers.Keys) {
    $p = $dossiers[$n]; if (-not $p) { continue }
    $existe = $p -like 'shell:*' -or (Test-Path -LiteralPath $p)
    $taille = $null; $nb = $null
    if ($existe -and -not $SansTailles -and $n -notmatch $sansTaille) {
        $m = Get-ChildItem -LiteralPath $p -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum
        $taille = Go ([double]$m.Sum); $nb = $m.Count
    }
    [ordered]@{ nom = $n; chemin = $p; existe = $existe; taille = $taille; fichiers = $nb; lancer = "Start-Process explorer.exe `"$p`"" }
})
$carte.lecteurs = @(Get-CimInstance Win32_LogicalDisk | ForEach-Object {
    $t = switch ([int]$_.DriveType) { 2 { 'amovible (clé USB, carte SD)' } 3 { 'disque local' } 4 { 'réseau' } 5 { 'CD/DVD' } default { 'autre' } }
    [ordered]@{ lettre = $_.DeviceID; nom = $_.VolumeName; type = $t; systeme_fichiers = $_.FileSystem; taille = $(if ($_.Size) { Go $_.Size }); libre = $(if ($_.Size) { Go $_.FreeSpace }); libre_pct = $(if ($_.Size) { [math]::Round(100 * $_.FreeSpace / $_.Size) }) }
})

# ------------------------------------------------------------------ 8. Démarrage, imprimantes, périphériques, réseau
Etape 'démarrage, imprimantes, périphériques, réseau'
# 23/11/2026 (test en vrai) : « quels programmes se lancent au démarrage ? » citait Steam, désactivé par l'utilisateur dans le Gestionnaire
# des tâches. Windows note ce choix dans StartupApproved (1er octet impair = désactivé) : un programme désactivé est dit comme tel.
$desactives = @{}
foreach ($cle in 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved', 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved') {
    foreach ($sous in 'Run', 'Run32', 'StartupFolder') {
        $k = Get-Item -LiteralPath "$cle\$sous" -ErrorAction SilentlyContinue; if (-not $k) { continue }
        foreach ($n in $k.GetValueNames()) { $v = $k.GetValue($n); if ($v -is [byte[]] -and $v.Length -and ($v[0] % 2) -eq 1) { $desactives[$n.ToLower()] = $true } }
    }
}
$carte.demarrage = @(Get-CimInstance Win32_StartupCommand -ErrorAction SilentlyContinue | ForEach-Object {
    $cmd = "$($_.Command)"; if ($cmd.Length -gt 160) { $cmd = $cmd.Substring(0, 160) + '…' }
    $nomB = "$($_.Name)".ToLower(); $off = $desactives.ContainsKey($nomB) -or $desactives.ContainsKey("$nomB.lnk") -or $desactives.ContainsKey(("$($_.Command)" -replace '^.*\\', '').ToLower())
    [ordered]@{ nom = $_.Name; commande = $cmd; lieu = $_.Location; actif = -not $off } })
# 15/11/2026 : « liste les tâches planifiées qui ne viennent pas de Microsoft » -> la carte n'en avait pas, et le 4B a conclu « il n'y en a
# pas » (faux : 31). Les tâches planifiées hors \Microsoft\ et actives, avec qui les a créées et quand elles se lancent (< 1 s).
$quand = @{ Logon = "à l'ouverture de session"; Boot = 'au démarrage du PC'; Daily = 'chaque jour'; Weekly = 'chaque semaine'; Monthly = 'chaque mois'; Time = 'à une heure fixe (parfois répétée)'; Event = 'sur un événement Windows'; Idle = 'quand le PC est inactif'; Registration = 'à sa création'; SessionStateChange = 'au verrouillage / déverrouillage' }
$carte.taches = @(Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $_.TaskPath -notlike '\Microsoft\*' -and $_.State -ne 'Disabled' } | ForEach-Object {
    $decl = @($_.Triggers | ForEach-Object { $k = $_.CimClass.CimClassName -replace '^MSFT_Task|Trigger$', ''; if ($quand[$k]) { $quand[$k] } else { $k } } | Select-Object -Unique) -join ', '
    [ordered]@{ nom = ($_.TaskName -replace '[-_]?S-1-5-21-[\d-]+$', '' -replace '_?\{[0-9A-F-]{36}\}$', ''); dossier = $_.TaskPath; auteur = "$($_.Author)"; quand = $(if ($decl) { $decl } else { 'à la demande' }) } })
$carte.imprimantes = @(Get-CimInstance Win32_Printer -ErrorAction SilentlyContinue | ForEach-Object { [ordered]@{ nom = $_.Name; par_defaut = [bool]$_.Default; port = $_.PortName; reseau = [bool]$_.Network } })
$classes = @{ Camera = 'caméra'; Image = 'caméra / scanner'; AudioEndpoint = 'audio'; Bluetooth = 'Bluetooth'; Keyboard = 'clavier'; Mouse = 'souris / pavé tactile'; Monitor = 'écran'; WPD = 'appareil portable (téléphone, clé)'; Biometric = 'biométrie (empreinte, visage)'; Printer = 'imprimante'; Net = 'carte réseau'; DiskDrive = 'disque'; Display = 'carte graphique'; Media = 'son / multimédia' }
$carte.peripheriques = @()
try {
    $carte.peripheriques = @(Get-PnpDevice -PresentOnly -ErrorAction Stop | Where-Object { $classes.ContainsKey("$($_.Class)") -and $_.FriendlyName -and $_.FriendlyName -notmatch '(?i)WAN Miniport|Microsoft Kernel Debug|Teredo|6to4|IP-HTTPS|Virtual|Hyper-V|Wi-Fi Direct|Bluetooth Device \(|Enumerator|RFCOMM|Generic Attribute|Protocol' } |
        Sort-Object Class, FriendlyName -Unique | ForEach-Object { [ordered]@{ type = $classes["$($_.Class)"]; nom = $_.FriendlyName; etat = "$($_.Status)" } })
} catch {}
$reseau = [ordered]@{ cartes = @(); wifi_connecte = $null }
try {
    $ips = @{}; Get-NetIPAddress -AddressFamily IPv4 -ErrorAction Stop | Where-Object { $_.IPAddress -notmatch '^(127\.|169\.254\.)' } | ForEach-Object { $ips[$_.InterfaceAlias] = $_.IPAddress }
    $reseau.cartes = @(Get-NetAdapter -ErrorAction Stop | ForEach-Object { [ordered]@{ nom = $_.Name; materiel = $_.InterfaceDescription; etat = "$($_.Status)"; vitesse = "$($_.LinkSpeed)"; ip_locale = $ips[$_.Name] } })
} catch {}
try {
    $w = (netsh wlan show interfaces) -join "`n"
    if ($w -match '(?m)^\s*SSID\s*:\s*(.+)$') { $reseau.wifi_connecte = $Matches[1].Trim() }   # le NOM du réseau seulement, jamais la clé
    if ($w -match '(?m)^\s*(Signal)\s*:\s*(.+)$') { $reseau.wifi_signal = $Matches[2].Trim() }
} catch {}
$carte.reseau = $reseau

# ------------------------------------------------------------------ 9. Navigateurs et applications par défaut
Etape 'navigateurs et applications par défaut'
$carte.navigateurs = @(Get-ChildItem 'HKLM:\SOFTWARE\Clients\StartMenuInternet', 'HKCU:\SOFTWARE\Clients\StartMenuInternet' -ErrorAction SilentlyContinue | ForEach-Object {
    $nom = (Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue).'(default)'; if (-not $nom) { $nom = $_.PSChildName }
    $cmd = (Get-ItemProperty (Join-Path $_.PSPath 'shell\open\command') -ErrorAction SilentlyContinue).'(default)'
    [ordered]@{ nom = $nom; exe = "$cmd".Trim('"') } } | Sort-Object { $_.nom } -Unique)
if (-not ('OotaCarte.Texte' -as [type])) {
    try { Add-Type -Namespace OotaCarte -Name Texte -MemberDefinition '[DllImport("shlwapi.dll", CharSet = CharSet.Unicode)] public static extern int SHLoadIndirectString(string src, System.Text.StringBuilder dst, int taille, IntPtr r);' } catch {}
}
function Nom-ProgId([string]$progId) {
    if (-not $progId) { return 'non défini (Windows choisit)' }
    $connus = @{ 'ChromeHTML' = 'Google Chrome'; 'ChromePDF' = 'Google Chrome'; 'MSEdgeHTM' = 'Microsoft Edge'; 'MSEdgePDF' = 'Microsoft Edge'; 'MSEdgeMHT' = 'Microsoft Edge'; 'IE.HTTP' = 'Internet Explorer'; 'BraveHTML' = 'Brave'; 'OperaStable' = 'Opera'; 'Acrobat.Document.DC' = 'Adobe Acrobat'; 'AcroExch.Document.DC' = 'Adobe Acrobat Reader'; 'VLC.mp4' = 'VLC'; 'VLC.mp3' = 'VLC'; 'txtfile' = 'Bloc-notes'; 'Applications\notepad.exe' = 'Bloc-notes' }
    foreach ($k in $connus.Keys) { if ($progId -like "$k*") { return "$($connus[$k]) ($progId)" } }
    if ($progId -match '^(FirefoxURL|FirefoxHTML|FirefoxPDF)') { return "Firefox ($progId)" }
    if ($progId -match '^VLC\.') { return "VLC ($progId)" }
    $nom = (Get-ItemProperty "Registry::HKEY_CLASSES_ROOT\$progId\Application" -ErrorAction SilentlyContinue).ApplicationName
    if ($nom -and $nom -match '^@' -and ('OotaCarte.Texte' -as [type])) { $sb = New-Object Text.StringBuilder 512; if ([OotaCarte.Texte]::SHLoadIndirectString($nom, $sb, 512, [IntPtr]::Zero) -eq 0) { $nom = $sb.ToString() } }
    if (-not $nom -or $nom -match '^@') {
        $cmd = (Get-ItemProperty "Registry::HKEY_CLASSES_ROOT\$progId\shell\open\command" -ErrorAction SilentlyContinue).'(default)'
        if ($cmd -match '^"?([^"]+?\.exe)') { $e = $Matches[1]; $nom = try { (Get-Item -LiteralPath ([Environment]::ExpandEnvironmentVariables($e)) -ErrorAction Stop).VersionInfo.FileDescription } catch { Split-Path $e -Leaf } }
    }
    if (-not $nom) { $nom = (Get-ItemProperty "Registry::HKEY_CLASSES_ROOT\$progId" -ErrorAction SilentlyContinue).'(default)' }
    if (-not $nom) { $nom = 'inconnu' }
    return "$nom ($progId)"
}
$assoc = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts'
$url = 'HKCU:\Software\Microsoft\Windows\Shell\Associations\UrlAssociations'
$carte.applications_par_defaut = @(
    foreach ($proto in 'http', 'https', 'mailto') { [ordered]@{ pour = "liens $proto"; application = (Nom-ProgId (Get-ItemProperty "$url\$proto\UserChoice" -ErrorAction SilentlyContinue).ProgId) } }
    foreach ($ext in '.pdf', '.html', '.txt', '.jpg', '.png', '.gif', '.mp4', '.mkv', '.avi', '.mp3', '.wav', '.docx', '.xlsx', '.pptx', '.zip', '.7z', '.rar', '.py', '.ps1', '.json', '.csv') {
        [ordered]@{ pour = "fichiers $ext"; application = (Nom-ProgId (Get-ItemProperty "$assoc\$ext\UserChoice" -ErrorAction SilentlyContinue).ProgId) } }
)

# ------------------------------------------------------------------ 10. Écriture : JSON + Markdown
Etape 'écriture de la carte'
$json = $carte | ConvertTo-Json -Depth 8
[IO.File]::WriteAllText((Join-Path $Sortie 'carte_machine.json'), $json, (New-Object Text.UTF8Encoding $false))

$m = $carte.materiel; $w = $carte.windows
$md = New-Object Text.StringBuilder
function L([string]$t = '') { [void]$md.AppendLine($t) }
L "# Carte de la machine (générée le $((Get-Date).ToString('dd/MM/yyyy à HH:mm')))"
L ''
L "> Écrite par ``outils\carte-machine.ps1`` (lecture seule). À régénérer si elle a plus de 7 jours."
L "> CHERCHER ICI : ``Select-String -Path `"$(Join-Path $Sortie 'carte_machine.md')`" -Pattern `"mot`" -Encoding UTF8`` (une ligne = un élément)."
L "> OUVRIR : copier la commande après « lancer : ». Ouvrir un programme ou une page ne modifie rien."
L ''
L '## Résumé'
L "- PC : $($m.fabricant) $($m.modele) ($($m.type))"
foreach ($c in $m.processeur) { L "- PROCESSEUR : $($c.nom) — $($c.coeurs) cœurs / $($c.threads) threads" }
L "- RAM : $($m.ram_totale) ($($m.ram_barrettes.Count) barrette(s) sur $($m.ram_emplacements) emplacement(s) : $(($m.ram_barrettes | ForEach-Object { "$($_.taille) à $($_.vitesse_mhz) MHz" }) -join ', '))"
foreach ($g in $m.cartes_graphiques) { L "- CARTE GRAPHIQUE : $($g.nom) — $($g.memoire) — pilote $($g.pilote) du $($g.date_pilote)$(if ($g.resolution) { " — $($g.resolution)" })" }
foreach ($d in $m.disques) { L "- DISQUE : $($d.nom) — $($d.type) $($d.bus) — $($d.taille) — santé $($d.sante)" }
foreach ($e in $m.ecrans) { L "- ÉCRAN : $($e.nom)$(if ($e.diagonale_pouces) { " — $($e.diagonale_pouces) pouces" })$(if ($e.affichage) { " — $($e.affichage)" })" }
if ($m.batterie) { L "- BATTERIE : $($m.batterie.charge_pct) % maintenant$(if ($m.batterie.sante_pct) { " — santé $($m.batterie.sante_pct) % ($($m.batterie.capacite))" })" } else { L '- BATTERIE : aucune détectée' }
L "- BIOS : $($m.bios)"
L "- WINDOWS : $($w.edition) $($w.version) (build $($w.build), $($w.architecture)) — installé le $($w.installe_le) — dernier démarrage $($w.dernier_demarrage)"
L "- LANGUE : affichage $($w.langue_affichage), format $($w.format_regional) — FUSEAU : $($w.fuseau) — NOM DU PC : $($w.nom_du_pc) — PowerShell $($w.powershell)"
L ''
L '## Lecteurs'
foreach ($l in $carte.lecteurs) { L "- LECTEUR $($l.lettre) $(if ($l.nom) { "« $($l.nom) » " })— $($l.type)$(if ($l.taille) { " — $($l.libre) libres sur $($l.taille) ($($l.libre_pct) % libre)" })" }
L ''
L '## Dossiers importants'
foreach ($d in $carte.dossiers) { L "- DOSSIER $($d.nom) : $($d.chemin)$(if ($d.taille) { " — $($d.taille), $($d.fichiers) fichiers" })$(if (-not $d.existe) { ' — (introuvable)' }) — lancer : $($d.lancer)" }
L ''
L '## Programmes par catégorie'
L '(pour « quel logiciel j''ai pour… ». Catégorie devinée d''après le nom : à vérifier si elle semble fausse.)'
$tous = @($carte.programmes | ForEach-Object { [pscustomobject]@{ nom = $_.nom; cat = $_.categorie } }) + @($carte.applications_menu_demarrer | Where-Object { $_.store } | ForEach-Object { [pscustomobject]@{ nom = $_.nom; cat = $_.categorie } })
foreach ($k in @($categories.Keys) + 'autre') {
    $noms = @($tous | Where-Object cat -eq $k | ForEach-Object nom | Sort-Object -Unique)
    if ($noms.Count) { L "- CATÉGORIE $k : $($noms -join ' ; ')" }
}
L ''
L "## Programmes installés ($($carte.programmes.Count))"
foreach ($p in $carte.programmes) { L "- PROGRAMME $($p.nom)$(if ($p.version) { " $($p.version)" }) — $(if ($p.editeur) { $p.editeur } else { 'éditeur inconnu' }) — $($p.categorie)$(if ($p.dossier) { " — dossier : $($p.dossier)" }) — lancer : $($p.lancer)" }
L ''
L "## Applications du menu Démarrer ($($carte.applications_menu_demarrer.Count)) — se lancent TOUTES avec Start-Process `"shell:AppsFolder\<AppID>`""
foreach ($a in $carte.applications_menu_demarrer) { L "- APPLI $($a.nom)$(if ($a.store) { ' (Microsoft Store / Windows)' }) — $($a.categorie) — lancer : $($a.lancer)" }
L ''
L "## Raccourcis ($($carte.raccourcis.Count))"
foreach ($r in $carte.raccourcis) { L "- RACCOURCI $($r.nom) [$($r.lieu)] -> $(if ($r.cible) { $r.cible } else { '(cible spéciale)' })$(if ($r.arguments) { " $($r.arguments)" }) — lancer : $($r.lancer)" }
L ''
L '## Pages de Paramètres Windows (ouvrir = Start-Process "ms-settings:<page>")'
foreach ($p in $carte.pages_parametres) { L "- PARAMÈTRES [$($p.theme)] $($p.page) — lancer : $($p.lancer)" }
L ''
L '## Panneaux et outils classiques de Windows'
foreach ($p in ($carte.panneaux_classiques | Where-Object present)) { L "- PANNEAU $($p.nom) — lancer : $($p.lancer)" }
L ''
L '## Programmes lancés au démarrage de Windows'
foreach ($d in @($carte.demarrage | Where-Object { $_.actif -ne $false })) { L "- DÉMARRAGE $($d.nom) — $($d.commande) [$($d.lieu)]" }
foreach ($d in @($carte.demarrage | Where-Object { $_.actif -eq $false })) { L "- DÉMARRAGE DÉSACTIVÉ (ne se lance PAS) $($d.nom) — désactivé dans les applications au démarrage" }
if (-not $carte.demarrage.Count) { L '- DÉMARRAGE (aucun trouvé)' }
L "  (pour les activer / désactiver : page Paramètres « applications au démarrage », Start-Process `"ms-settings:startupapps`")"
L ''
L '## Tâches planifiées (hors Microsoft, actives)'
foreach ($t in $carte.taches) { L "- TÂCHE PLANIFIÉE $($t.nom) — de : $(if ($t.auteur) { $t.auteur } else { 'inconnu' }) — se lance : $($t.quand) [$($t.dossier)]" }
if (-not $carte.taches.Count) { L '- TÂCHE PLANIFIÉE (aucune trouvée hors Microsoft)' }
L "  (pour les voir ou les désactiver : Planificateur de tâches, Start-Process `"taskschd.msc`")"
L ''
L '## Imprimantes'
foreach ($i in $carte.imprimantes) { L "- IMPRIMANTE $($i.nom)$(if ($i.par_defaut) { ' (PAR DÉFAUT)' }) — port $($i.port)" }
L ''
L '## Périphériques branchés'
foreach ($p in $carte.peripheriques) { L "- PÉRIPHÉRIQUE [$($p.type)] $($p.nom) — $($p.etat)" }
L ''
L '## Réseau (sans aucun mot de passe)'
foreach ($c in $carte.reseau.cartes) { L "- RÉSEAU $($c.nom) — $($c.materiel) — $($c.etat)$(if ($c.etat -eq 'Up') { " — $($c.vitesse)" })$(if ($c.ip_locale) { " — IP locale $($c.ip_locale)" })" }
if ($carte.reseau.wifi_connecte) { L "- WI-FI CONNECTÉ : $($carte.reseau.wifi_connecte)$(if ($carte.reseau.wifi_signal) { " (signal $($carte.reseau.wifi_signal))" })" }
L ''
L '## Navigateurs et applications par défaut'
foreach ($n in $carte.navigateurs) { L "- NAVIGATEUR $($n.nom) — $($n.exe)" }
foreach ($a in $carte.applications_par_defaut) { L "- PAR DÉFAUT pour les $($a.pour) : $($a.application)" }
L "  (pour changer : Start-Process `"ms-settings:defaultapps`" ; c'est l'utilisateur qui choisit)"

$fMd = Join-Path $Sortie 'carte_machine.md'
[IO.File]::WriteAllText($fMd, $md.ToString(), (New-Object Text.UTF8Encoding $true))   # avec BOM : lisible même sans -Encoding UTF8
Etape 'terminé'
Write-Host ("Carte écrite : {0} ({1} programmes, {2} applis, {3} raccourcis, {4} pages de Paramètres) en {5:N0} s" -f $fMd, $carte.programmes.Count, $carte.applications_menu_demarrer.Count, $carte.raccourcis.Count, $carte.pages_parametres.Count, $chrono.Elapsed.TotalSeconds) -ForegroundColor Green
