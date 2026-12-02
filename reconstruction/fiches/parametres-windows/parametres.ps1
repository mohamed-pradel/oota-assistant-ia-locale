# ============================================================================
#  parametres.ps1 : boîte à outils des paramètres Windows (sans droits admin)
#  Chaque action fait le réglage, le relit et affiche « Avant -> Après ».
#  Aide : parametres.ps1 liste      État général : parametres.ps1 etat
# ============================================================================
param([Parameter(Position = 0)][string]$Action = 'liste',
      [Parameter(Position = 1)][string]$Valeur,
      [Parameter(Position = 2)][string]$Option)

$ErrorActionPreference = 'Stop'
$adv  = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$pers = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'

# ---------------------------------------------------------------- utilitaires
Add-Type -ErrorAction SilentlyContinue -TypeDefinition @'
using System; using System.Runtime.InteropServices;
public static class NativeW {
  [DllImport("user32.dll", CharSet=CharSet.Auto)] public static extern int SystemParametersInfo(int a, int b, string c, int d);
  [DllImport("user32.dll")] public static extern int SystemParametersInfo(int a, int b, IntPtr c, int d);
  [DllImport("user32.dll")] public static extern int SystemParametersInfo(int a, int b, ref int c, int d);
  [DllImport("user32.dll", CharSet=CharSet.Auto)] public static extern IntPtr SendMessageTimeout(IntPtr h, int m, IntPtr w, string l, int f, int t, out IntPtr r);
  [DllImport("user32.dll")] public static extern int GetSystemMetrics(int i);
  public static void Notifier(string zone) { IntPtr r; SendMessageTimeout((IntPtr)0xffff, 0x1A, IntPtr.Zero, zone, 2, 3000, out r); }
}
[ComImport, Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IAudioEndpointVolume {
  int f1(); int f2(); int f3(); int f4();
  int SetMasterVolumeLevelScalar(float l, ref Guid g); int f6();
  int GetMasterVolumeLevelScalar(out float l); int f8(); int f9(); int f10(); int f11();
  int SetMute([MarshalAs(UnmanagedType.Bool)] bool m, ref Guid g); int GetMute([MarshalAs(UnmanagedType.Bool)] out bool m); }
[ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IMMDevice { int Activate(ref Guid id, int ctx, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object o); }
[ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IMMDeviceEnumerator { int f1(); int GetDefaultAudioEndpoint(int flow, int role, out IMMDevice d); }
[ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class MMDeviceEnumeratorCom { }
public static class Son {
  static IAudioEndpointVolume V() { var e = (IMMDeviceEnumerator)(new MMDeviceEnumeratorCom()); IMMDevice d; Marshal.ThrowExceptionForHR(e.GetDefaultAudioEndpoint(0, 1, out d));
    Guid id = typeof(IAudioEndpointVolume).GUID; object o; Marshal.ThrowExceptionForHR(d.Activate(ref id, 23, IntPtr.Zero, out o)); return (IAudioEndpointVolume)o; }
  public static int Volume { get { float v; Marshal.ThrowExceptionForHR(V().GetMasterVolumeLevelScalar(out v)); return (int)Math.Round(v * 100); }
                             set { Guid g = Guid.Empty; Marshal.ThrowExceptionForHR(V().SetMasterVolumeLevelScalar(Math.Max(0, Math.Min(100, value)) / 100f, ref g)); } }
  public static bool Muet { get { bool m; Marshal.ThrowExceptionForHR(V().GetMute(out m)); return m; }
                            set { Guid g = Guid.Empty; Marshal.ThrowExceptionForHR(V().SetMute(value, ref g)); } }
}
'@

function Lire($chemin, $nom) { try { (Get-ItemProperty -Path $chemin -Name $nom -ErrorAction Stop).$nom } catch { $null } }
function Ecrire($chemin, $nom, $val, $type = 'DWord') { if (-not (Test-Path $chemin)) { New-Item $chemin -Force | Out-Null }; Set-ItemProperty -Path $chemin -Name $nom -Value $val -Type $type }
function OnOff($v) {
    switch -regex ("$v".ToLower()) {
        '^(on|oui|active|activer|activé|1|true|marche|allume|allumer)$' { return $true }
        '^(off|non|desactive|désactive|desactiver|désactiver|0|false|arret|arrêt|eteint|éteint|eteindre|éteindre)$' { return $false }
        default { throw "Valeur attendue : on ou off (reçu : '$v')" } }
}
function Rapport($quoi, $avant, $apres) {
    Write-Output ("{0} : {1} -> {2}" -f $quoi, $avant, $apres)
    if ("$avant" -eq "$apres") { Write-Output "(déjà réglé ainsi, ou réglage inchangé)" } else { Write-Output "OK : réglage modifié et vérifié." }
}
function Texte($b) { if ($b) { 'activé' } else { 'désactivé' } }

# Réglages simples on/off (registre utilisateur)
$bascules = [ordered]@{
  'notifications'     = @{ C = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\PushNotifications'; N = 'ToastEnabled'; On = 1; Off = 0; Z = 'Policy' }
  'transparence'      = @{ C = $pers; N = 'EnableTransparency'; On = 1; Off = 0; Z = 'ImmersiveColorSet' }
  'presse-papiers'    = @{ C = 'HKCU:\Software\Microsoft\Clipboard'; N = 'EnableClipboardHistory'; On = 1; Off = 0; Z = '' }
  'mode-jeu'          = @{ C = 'HKCU:\Software\Microsoft\GameBar'; N = 'AutoGameModeEnabled'; On = 1; Off = 0; Z = '' }
  'extensions'        = @{ C = $adv; N = 'HideFileExt'; On = 0; Off = 1; Z = 'ShellState' }
  'fichiers-caches'   = @{ C = $adv; N = 'Hidden'; On = 1; Off = 2; Z = 'ShellState' }
  'icones-bureau'     = @{ C = $adv; N = 'HideIcons'; On = 0; Off = 1; Z = 'ShellState'; Explorer = $true }
  'vue-taches'        = @{ C = $adv; N = 'ShowTaskViewButton'; On = 1; Off = 0; Z = 'TraySettings' }
  'widgets'           = @{ C = $adv; N = 'TaskbarDa'; On = 1; Off = 0; Z = 'TraySettings' }
  'secondes-horloge'  = @{ C = $adv; N = 'ShowSecondsInSystemClock'; On = 1; Off = 0; Z = 'TraySettings' }
  'localisation'      = @{ C = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location'; N = 'Value'; On = 'Allow'; Off = 'Deny'; Type = 'String'; Z = '' }
  'webcam'            = @{ C = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam'; N = 'Value'; On = 'Allow'; Off = 'Deny'; Type = 'String'; Z = '' }
  'micro'             = @{ C = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone'; N = 'Value'; On = 'Allow'; Off = 'Deny'; Type = 'String'; Z = '' }
}

# Pages Paramètres (mot-clé français -> ms-settings)
$pages = [ordered]@{
  'écran|ecran|affichage|résolution|resolution|mise à l.échelle|echelle' = 'display'; 'éclairage nocturne|eclairage nocturne|nuit' = 'nightlight'
  'son|audio|haut-parleur|casque|sortie audio' = 'sound'; 'notifications' = 'notifications'; 'concentration|ne pas déranger|ne pas deranger' = 'quiethours'
  'alimentation|veille|batterie|énergie|energie' = 'powersleep'; 'stockage|disque|espace' = 'storagesense'; 'multitâche|multitache|fenêtres|ancrage' = 'multitasking'
  'presse-papiers|presse papiers' = 'clipboard'; 'bureau à distance|bureau a distance' = 'remotedesktop'; 'informations système|à propos|a propos|nom du pc' = 'about'
  'bluetooth|appareils' = 'bluetooth'; 'imprimante|scanner' = 'printers'; 'souris' = 'mousetouchpad'; 'pavé tactile|pave tactile|touchpad' = 'devices-touchpad'
  'stylet|pen' = 'pen'; 'exécution automatique|execution automatique|autoplay' = 'autoplay'; 'usb' = 'usb'; 'clavier' = 'keyboard'
  'wi-fi|wifi' = 'network-wifi'; 'réseau|reseau|internet|ethernet' = 'network-status'; 'vpn' = 'network-vpn'; 'mode avion|avion' = 'network-airplanemode'
  'proxy' = 'network-proxy'; 'point d.accès|point d.acces|partage de connexion|hotspot' = 'network-mobilehotspot'
  'fond d.écran|fond d.ecran|arrière-plan|arriere-plan' = 'personalization-background'; 'couleurs|thème sombre|theme sombre|mode sombre|accent' = 'colors'
  'thèmes|themes' = 'themes'; 'écran de verrouillage|ecran de verrouillage' = 'lockscreen'; 'démarrer|demarrer|menu démarrer' = 'personalization-start'
  'barre des tâches|barre des taches' = 'taskbar'; 'polices' = 'fonts'
  'applications installées|applications installees|désinstaller|desinstaller' = 'appsfeatures'; 'applications par défaut|applications par defaut|navigateur par défaut|navigateur par defaut' = 'defaultapps'
  'applications au démarrage|applications au demarrage|démarrage|demarrage' = 'startupapps'; 'cartes hors connexion' = 'maps'
  'compte|comptes|mon compte' = 'yourinfo'; 'connexion|mot de passe|code pin|windows hello' = 'signinoptions'; 'e-mail|email|comptes de messagerie' = 'emailandaccounts'
  'famille' = 'family-group'; 'sauvegarde windows|sauvegarde' = 'backup'
  'date|heure|fuseau' = 'dateandtime'; 'langue|région|region' = 'regionlanguage'; 'saisie|correction' = 'typing'; 'voix|reconnaissance vocale' = 'speech'
  'jeux|game bar|mode jeu' = 'gaming-gamebar'; 'captures|enregistrement de jeu' = 'gaming-gamedvr'
  'accessibilité|accessibilite' = 'easeofaccess'; 'taille du texte|texte plus grand' = 'easeofaccess-display'; 'pointeur|curseur' = 'easeofaccess-mousepointer'
  'loupe' = 'easeofaccess-magnifier'; 'contraste' = 'easeofaccess-highcontrast'; 'narrateur' = 'easeofaccess-narrator'; 'sous-titres' = 'easeofaccess-closedcaptioning'
  'confidentialité|confidentialite|sécurité windows|securite windows' = 'privacy'; 'localisation|position' = 'privacy-location'
  'caméra|camera|webcam' = 'privacy-webcam'; 'micro|microphone' = 'privacy-microphone'
  'windows update|mise à jour|mise a jour|mises à jour' = 'windowsupdate'; 'récupération|recuperation|réinitialiser|reinitialiser' = 'recovery'
  'activation|licence' = 'activation'; 'développeurs|developpeurs' = 'developers'; 'sécurité|securite|antivirus|pare-feu|defender' = 'windowsdefender'
}

# Bluetooth / Wi-Fi via l'API Windows (sans admin)
function Radios {
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    $m = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
    $script:attendre = { param($op, $type) $t = $m.MakeGenericMethod($type).Invoke($null, @($op)); $t.Wait(-1) | Out-Null; $t.Result }.GetNewClosure()
    [void][Windows.Devices.Radios.Radio, Windows.System.Devices, ContentType = WindowsRuntime]
    [void](& $script:attendre ([Windows.Devices.Radios.Radio]::RequestAccessAsync()) ([Windows.Devices.Radios.RadioAccessStatus]))
    & $script:attendre ([Windows.Devices.Radios.Radio]::GetRadiosAsync()) ([System.Collections.Generic.IReadOnlyList[Windows.Devices.Radios.Radio]])
}
# --- Wi-Fi : état réel de la connexion (netsh, sans droits admin ; Windows en français ou en anglais)
$dernierWifi = Join-Path $env:LOCALAPPDATA 'oOTA\dernier-wifi.txt'
function Wifi-Etat {
    $l = @(netsh wlan show interfaces)
    $etat = (@($l | Where-Object { $_ -match '^\s*(État|Etat|State)\s*:' }) | Select-Object -First 1) -replace '^[^:]*:\s*', ''
    $ssid = (@($l | Where-Object { $_ -match '^\s*SSID\s*:' }) | Select-Object -First 1) -replace '^[^:]*:\s*', ''
    [pscustomobject]@{ connecte = ("$etat".Trim() -match '^(connecté|connecte|connected)$'); etat = "$etat".Trim(); ssid = "$ssid".Trim() }
}
function Wifi-Profils { @(netsh wlan show profiles | Where-Object { $_ -match '^\s*(Profil|All User Profile|User Profile).*:\s*\S' } | ForEach-Object { ($_ -replace '^[^:]*:\s*', '').Trim() }) }
function Wifi-Visibles { @(netsh wlan show networks | Where-Object { $_ -match '^\s*SSID\s+\d+\s*:' } | ForEach-Object { ($_ -replace '^[^:]*:\s*', '').Trim() } | Where-Object { $_ }) }
function Radio($genre, $valeur) {
    $liste = @(Radios) | Where-Object { "$($_.Kind)" -eq $genre }
    if (-not $liste) { throw "Aucune radio $genre trouvée sur ce PC." }
    $avant = ($liste | ForEach-Object { "$($_.State)" }) -join ','
    if ($valeur -and $valeur -ne 'etat') {
        $cible = if (OnOff $valeur) { 'On' } else { 'Off' }
        foreach ($r in $liste) { [void](& $script:attendre ($r.SetStateAsync($cible)) ([Windows.Devices.Radios.RadioAccessStatus])) }
        Start-Sleep -Milliseconds 800
        $apres = (@(Radios) | Where-Object { "$($_.Kind)" -eq $genre } | ForEach-Object { "$($_.State)" }) -join ','
        Rapport $genre $avant $apres
    } else { Write-Output "$genre : $avant" }
}

# Point d'accès sans fil mobile (le PC partage sa connexion Internet en Wi-Fi) via l'API Windows (sans admin). 17/11/2026.
function Asynchrone($op, $type) {
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    $m = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
    $t = $m.MakeGenericMethod($type).Invoke($null, @($op)); $t.Wait(-1) | Out-Null; $t.Result
}
function PointAcces($valeur) {
    [void][Windows.Networking.Connectivity.NetworkInformation, Windows.Networking.Connectivity, ContentType = WindowsRuntime]
    [void][Windows.Networking.NetworkOperators.NetworkOperatorTetheringManager, Windows.Networking.NetworkOperators, ContentType = WindowsRuntime]
    $profil = [Windows.Networking.Connectivity.NetworkInformation]::GetInternetConnectionProfile()
    if (-not $profil) { throw "Le PC n'a pas de connexion Internet : rien à partager." }
    $tm = [Windows.Networking.NetworkOperators.NetworkOperatorTetheringManager]::CreateFromConnectionProfile($profil)
    $etat = { if ("$($tm.TetheringOperationalState)" -eq 'On') { 'activé' } else { 'désactivé' } }
    $avant = & $etat
    if ($valeur -and $valeur -ne 'etat') {
        $op = if (OnOff $valeur) { $tm.StartTetheringAsync() } else { $tm.StopTetheringAsync() }
        $r = Asynchrone $op ([Windows.Networking.NetworkOperators.NetworkOperatorTetheringOperationResult])
        if ("$($r.Status)" -ne 'Success') { throw "Windows a refusé : $($r.Status) $($r.AdditionalErrorMessage)" }
        Start-Sleep -Milliseconds 800
        Rapport "Point d'accès mobile" $avant (& $etat)
    } else { "Point d'accès mobile : $avant" }
    if ((& $etat) -eq 'activé') {
        $cfg = $tm.GetCurrentAccessPointConfiguration()
        "Nom du réseau (à choisir sur le téléphone) : $($cfg.Ssid)"
        "Mot de passe : $($cfg.Passphrase)"
        "Appareils connectés : $($tm.ClientCount) / $($tm.MaxClientCount)"
    }
}

function Aide {
@"
Usage : parametres.ps1 <action> [valeur] [option]      (toutes les actions vérifient le résultat)

SYSTÈME
  luminosite <0-100|etat>            volume <0-100|+10|-10|etat>       muet <on|off>
  ecran-extinction <minutes> [batterie]   (0 = jamais)               veille <minutes> [batterie]  (0 = jamais)
  mode-alimentation <liste|nom>      notifications <on|off>           presse-papiers <on|off>
APPAREILS
  bluetooth <on|off|etat>            souris-vitesse <1-20|etat>        souris-boutons <normal|inverse>
  molette-lignes <1-100|etat>        imprimante <liste|defaut "Nom">
RÉSEAU
  wifi <on|off|etat>                 mode-avion <on|off|etat>          wifi-reseaux
  wifi-connecter "Nom du réseau"     wifi-deconnecter
  point-acces <on|off|etat>          (le PC partage sa connexion : un téléphone peut s'y connecter)
PERSONNALISATION
  theme <sombre|clair|etat>          transparence <on|off>            fond-ecran "C:\chemin\image.jpg"
  barre-alignement <gauche|centre>   barre-recherche <masquer|icone|boite>
  widgets <on|off>   vue-taches <on|off>   secondes-horloge <on|off>   icones-bureau <on|off>
EXPLORATEUR
  extensions <on|off>   (afficher les extensions)    fichiers-caches <on|off>   redemarrer-explorateur
APPLICATIONS
  demarrage <liste | desactiver "Nom" | activer "Nom">   (ou en un seul mot : demarrage "desactiver Nom")
AFFICHAGE
  eclairage-nocturne <on|off|etat>   (mode nuit, filtre de lumière bleue)
HEURE ET LANGUE
  fuseau <liste [mot] | Id>          format-regional <fr-FR|ar-MA|en-US...>
JEUX / CONFIDENTIALITÉ
  mode-jeu <on|off>   localisation <on|off>   webcam <on|off>   micro <on|off>
AUTRE
  ouvrir "<page en français>"  (ex. : ouvrir "éclairage nocturne", ouvrir "windows update")
  etat                               (résumé de tous les réglages)
NÉCESSITE ADMIN (impossible ici) : Windows Update, Defender, pare-feu, nom du PC, comptes, heure automatique.
"@
}

# ------------------------------------------------------------------ actions
try {
switch -regex ($Action.ToLower()) {
  '^(liste|aide|help)$' { Aide }

  '^etat$' {
    $t = Lire $pers 'AppsUseLightTheme'
    "Luminosité      : $((Get-CimInstance -Namespace root/WMI -ClassName WmiMonitorBrightness -ErrorAction SilentlyContinue).CurrentBrightness) %"
    "Volume          : $([Son]::Volume) % $(if ([Son]::Muet) { '(muet)' })"
    "Thème           : $(if ($t -eq 0) { 'sombre' } else { 'clair' })"
    foreach ($k in $bascules.Keys) { $b = $bascules[$k]; $v = Lire $b.C $b.N; "{0,-15} : {1}" -f $k, $(if ($null -eq $v) { '(par défaut)' } elseif ("$v" -eq "$($b.On)") { 'activé' } else { 'désactivé' }) }
    $sp = 0; [void][NativeW]::SystemParametersInfo(0x70, 0, [ref]$sp, 0); "Souris vitesse  : $sp / 20"
    "Alignement barre: $(if ((Lire $adv 'TaskbarAl') -eq 0) { 'gauche' } else { 'centre' })"
    "Fuseau          : $((Get-TimeZone).Id)"
    "Format régional : $((Get-Culture).Name)"
    try { Radio 'Bluetooth' $null; Radio 'WiFi' $null } catch { "Radios : $($_.Exception.Message)" }
  }

  '^luminosite$' {
    $avant = (Get-CimInstance -Namespace root/WMI -ClassName WmiMonitorBrightness).CurrentBrightness
    if (-not $Valeur -or $Valeur -eq 'etat') { "Luminosité : $avant %"; break }
    $m = Get-CimInstance -Namespace root/WMI -ClassName WmiMonitorBrightnessMethods
    Invoke-CimMethod -InputObject $m -MethodName WmiSetBrightness -Arguments @{ Timeout = 1; Brightness = [byte][math]::Max(0, [math]::Min(100, [int]$Valeur)) } | Out-Null
    Start-Sleep -Milliseconds 400; Rapport 'Luminosité' "$avant %" "$((Get-CimInstance -Namespace root/WMI -ClassName WmiMonitorBrightness).CurrentBrightness) %"
  }

  '^volume$' {
    $avant = [Son]::Volume
    if (-not $Valeur -or $Valeur -eq 'etat') { "Volume : $avant % $(if ([Son]::Muet) { '(muet)' })"; break }
    $cible = if ($Valeur -match '^[+-]\d+$') { $avant + [int]$Valeur } else { [int]$Valeur }
    [Son]::Volume = $cible; if ([Son]::Muet -and $cible -gt 0) { [Son]::Muet = $false }
    Rapport 'Volume' "$avant %" "$([Son]::Volume) %"
  }
  '^muet$' { $avant = Texte ([Son]::Muet); [Son]::Muet = (OnOff $Valeur); Rapport 'Muet' $avant (Texte ([Son]::Muet)) }

  '^(ecran-extinction|veille)$' {
    $mode = if ($Option -match 'batterie|dc') { 'dc' } else { 'ac' }
    $param = if ($Action -eq 'veille') { 'standby' } else { 'monitor' }
    $sous = if ($Action -eq 'veille') { 'SUB_SLEEP STANDBYIDLE' } else { 'SUB_VIDEO VIDEOIDLE' }
    $lire = { $l = (powercfg /query SCHEME_CURRENT $sous.Split(' ')[0] $sous.Split(' ')[1] | Select-String 'Index actuel|Current' | Select-Object -Index $(if ($mode -eq 'ac') { 0 } else { 1 })).Line; $s = [Convert]::ToInt32(($l -split ':')[-1].Trim(), 16); if ($s -eq 0) { 'jamais' } else { "$([int]($s/60)) min" } }
    $avant = & $lire
    powercfg /change "$param-timeout-$mode" ([int]$Valeur) | Out-Null
    Rapport "$(if ($Action -eq 'veille') { 'Mise en veille' } else { 'Extinction écran' }) ($(if ($mode -eq 'ac') { 'sur secteur' } else { 'sur batterie' }))" $avant (& $lire)
  }

  '^mode-alimentation$' {
    $liste = powercfg /list | Select-String 'GUID' | ForEach-Object { if ($_.Line -match '([0-9a-f-]{36})\s+\((.+?)\)(\s*\*)?') { [pscustomobject]@{ Guid = $Matches[1]; Nom = $Matches[2]; Actif = [bool]$Matches[3] } } }
    if (-not $Valeur -or $Valeur -eq 'liste') { $liste | ForEach-Object { "{0} {1}" -f $(if ($_.Actif) { '* ' } else { '  ' }), $_.Nom }; break }
    $cible = $liste | Where-Object { $_.Nom -match [regex]::Escape($Valeur) -or ($Valeur -match 'perf' -and $_.Nom -match 'perf') -or ($Valeur -match 'eco|économ|econom' -and $_.Nom -match 'conom') -or ($Valeur -match 'equil|équil|normal' -and $_.Nom -match 'quilib|normale') } | Select-Object -First 1
    if (-not $cible) { throw "Mode introuvable. Modes disponibles : $(($liste.Nom) -join ', ')" }
    $avant = ($liste | Where-Object Actif).Nom; powercfg /setactive $cible.Guid | Out-Null
    Rapport "Mode d'alimentation" $avant ((powercfg /getactivescheme) -replace '.*\((.+)\).*', '$1')
  }

  '^theme$' {
    $etat = { if ((Lire $pers 'AppsUseLightTheme') -eq 0) { 'sombre' } else { 'clair' } }
    $avant = & $etat; if (-not $Valeur -or $Valeur -eq 'etat') { "Thème : $avant"; break }
    $v = if ($Valeur -match 'sombre|noir|dark|nuit') { 0 } elseif ($Valeur -match 'clair|blanc|light|jour') { 1 } else { throw "Valeur attendue : sombre ou clair" }
    Ecrire $pers 'AppsUseLightTheme' $v; Ecrire $pers 'SystemUsesLightTheme' $v; [NativeW]::Notifier('ImmersiveColorSet')
    Rapport 'Thème' $avant (& $etat)
  }

  '^fond-ecran$' {
    if (-not (Test-Path $Valeur)) { throw "Image introuvable : $Valeur" }
    $avant = (Get-ItemProperty 'HKCU:\Control Panel\Desktop').WallPaper
    [void][NativeW]::SystemParametersInfo(20, 0, (Resolve-Path $Valeur).Path, 3)
    Rapport "Fond d'écran" $avant (Get-ItemProperty 'HKCU:\Control Panel\Desktop').WallPaper
  }

  '^barre-alignement$' {
    $e = { if ((Lire $adv 'TaskbarAl') -eq 0) { 'gauche' } else { 'centre' } }; $avant = & $e
    Ecrire $adv 'TaskbarAl' $(if ($Valeur -match 'gauche') { 0 } else { 1 }); [NativeW]::Notifier('TraySettings')
    Rapport 'Alignement de la barre des tâches' $avant (& $e)
  }
  '^barre-recherche$' {
    $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'; $noms = @{ 0 = 'masquée'; 1 = 'icône'; 2 = 'boîte'; 3 = 'bouton' }
    $avant = $noms[[int](Lire $k 'SearchboxTaskbarMode')]
    $v = if ($Valeur -match 'masq|cach|off') { 0 } elseif ($Valeur -match 'ic') { 1 } elseif ($Valeur -match 'bo') { 2 } else { throw "Valeur : masquer, icone ou boite" }
    Ecrire $k 'SearchboxTaskbarMode' $v; [NativeW]::Notifier('TraySettings'); Rapport 'Recherche (barre des tâches)' $avant $noms[[int](Lire $k 'SearchboxTaskbarMode')]
  }

  '^redemarrer-explorateur$' { Stop-Process -Name explorer -Force; Start-Sleep 2; if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer }; "OK : Explorateur Windows redémarré." }

  '^bluetooth$'  { Radio 'Bluetooth' $Valeur }
  '^wifi$'       {   # carte Wi-Fi allumée / éteinte ; l'état dit AUSSI si le PC est connecté (19:39 : « WiFi : On » laissait croire que tout allait bien)
    Radio 'WiFi' $Valeur
    $e = Wifi-Etat; "Connexion : $(if ($e.connecte) { "connecté à « $($e.ssid) »" } else { 'pas connecté à un réseau (pour se reconnecter : wifi-connecter)' })"
  }
  '^(point-acces|point-d-acces|hotspot|partage-connexion)$' { PointAcces $Valeur }
  '^mode-avion$' {
    if (-not $Valeur -or $Valeur -eq 'etat') { @(Radios) | ForEach-Object { "$($_.Kind) : $($_.State)" }; break }
    $cible = if (OnOff $Valeur) { 'Off' } else { 'On' }   # mode avion ON = radios OFF
    foreach ($r in @(Radios)) { [void](& $script:attendre ($r.SetStateAsync($cible)) ([Windows.Devices.Radios.RadioAccessStatus])) }
    Start-Sleep -Milliseconds 800; $etats = @(Radios) | ForEach-Object { "$($_.Kind) : $($_.State)" }
    if (@(Radios | Where-Object { "$($_.State)" -ne $cible }).Count) { throw "mode avion pas appliqué à toutes les radios ($($etats -join ', '))" }
    "Mode avion : -> $(if ($cible -eq 'Off') { 'activé' } else { 'désactivé' }) ($($etats -join ', '))"; "OK : vérifié sur toutes les radios."
  }
  '^wifi-reseaux$'     { "Réseaux Wi-Fi enregistrés : $((Wifi-Profils) -join ', ')"; $e = Wifi-Etat; "Maintenant : $(if ($e.connecte) { "connecté à « $($e.ssid) »" } else { 'pas connecté' })" }
  # 20/11/2026 (l'utilisateur : « réactive la connexion » -> « Il n'existe aucun profil «  » », puis « le Wi-Fi est réactivé, c'est réussi », faux) :
  # sans nom, l'outil ne savait pas où se reconnecter et ne vérifiait rien. Maintenant : on retient le réseau qu'on coupe, on accepte
  # un bout de nom (« D8C6 »), on allume la carte Wi-Fi si besoin, on attend la connexion et on dit l'état RÉEL (ÉCHEC sinon).
  '^wifi-connecter$' {
    $avant = Wifi-Etat
    if ($avant.connecte -and (-not $Valeur -or $avant.ssid -like "*$Valeur*")) { "Wi-Fi : déjà connecté à « $($avant.ssid) »"; "OK : vérifié, le PC est connecté."; break }
    $profils = @(Wifi-Profils)
    $nom = if ($Valeur) { @($profils | Where-Object { $_ -eq $Valeur }) + @($profils | Where-Object { $_ -like "*$Valeur*" }) | Select-Object -First 1 }
           elseif ((Test-Path $dernierWifi) -and ((Get-Content $dernierWifi -Raw -Encoding UTF8).Trim() -in $profils)) { (Get-Content $dernierWifi -Raw -Encoding UTF8).Trim() }
           else { @(Wifi-Visibles) | Where-Object { $_ -in $profils } | Select-Object -First 1 }
    if (-not $nom) { throw "aucun réseau Wi-Fi enregistré ne correspond$(if ($Valeur) { " à « $Valeur »" }) (réseaux enregistrés : $($profils -join ', '))" }
    try { if (@(Radios | Where-Object { "$($_.Kind)" -eq 'WiFi' -and "$($_.State)" -ne 'On' }).Count) { [void](Radio 'WiFi' 'on'); Start-Sleep 2 } } catch {}
    netsh wlan connect name="$nom" | Out-Null
    $apres = Wifi-Etat; for ($i = 0; $i -lt 15 -and -not ($apres.connecte -and $apres.ssid -eq $nom); $i++) { Start-Sleep 1; $apres = Wifi-Etat }
    if (-not $apres.connecte) { throw "toujours pas connecté après 15 s (réseau essayé : « $nom », état : $($apres.etat)). Le réseau est peut-être hors de portée." }
    "Wi-Fi : $(if ($avant.connecte) { "connecté à « $($avant.ssid) »" } else { 'déconnecté' }) -> connecté à « $($apres.ssid) »"
    "OK : vérifié, le PC est connecté à « $($apres.ssid) »."
  }
  '^wifi-deconnecter$' {
    $avant = Wifi-Etat
    if (-not $avant.connecte) { "Wi-Fi : déjà déconnecté"; "OK : vérifié, le PC n'est connecté à aucun réseau Wi-Fi."; break }
    try { New-Item -ItemType Directory -Force (Split-Path $dernierWifi) | Out-Null; [IO.File]::WriteAllText($dernierWifi, $avant.ssid, (New-Object Text.UTF8Encoding $false)) } catch {}
    netsh wlan disconnect | Out-Null
    $apres = Wifi-Etat; for ($i = 0; $i -lt 5 -and $apres.connecte; $i++) { Start-Sleep 1; $apres = Wifi-Etat }
    if ($apres.connecte) { throw "toujours connecté à « $($apres.ssid) » après 5 s" }
    "Wi-Fi : connecté à « $($avant.ssid) » -> déconnecté"
    "OK : vérifié, le PC n'est plus connecté (je me reconnecterai à « $($avant.ssid) » quand tu me le demanderas)."
  }

  '^souris-vitesse$' {
    $sp = 0; [void][NativeW]::SystemParametersInfo(0x70, 0, [ref]$sp, 0); $avant = $sp
    if (-not $Valeur -or $Valeur -eq 'etat') { "Vitesse de la souris : $avant / 20"; break }
    [void][NativeW]::SystemParametersInfo(0x71, 0, [IntPtr][int][math]::Max(1, [math]::Min(20, [int]$Valeur)), 3)
    $sp = 0; [void][NativeW]::SystemParametersInfo(0x70, 0, [ref]$sp, 0); Rapport 'Vitesse de la souris (1-20)' $avant $sp
  }
  '^souris-boutons$' {
    $avant = if ([NativeW]::GetSystemMetrics(23)) { 'inversés' } else { 'normaux' }
    [void][NativeW]::SystemParametersInfo(0x21, $(if ($Valeur -match 'inv|gauch') { 1 } else { 0 }), [IntPtr]::Zero, 3)
    Rapport 'Boutons de la souris' $avant $(if ([NativeW]::GetSystemMetrics(23)) { 'inversés' } else { 'normaux' })
  }
  '^molette-lignes$' {
    $l = 0; [void][NativeW]::SystemParametersInfo(0x68, 0, [ref]$l, 0); $avant = $l
    if (-not $Valeur -or $Valeur -eq 'etat') { "Molette : $avant lignes par cran"; break }
    [void][NativeW]::SystemParametersInfo(0x69, [int]$Valeur, [IntPtr]::Zero, 3)
    $l = 0; [void][NativeW]::SystemParametersInfo(0x68, 0, [ref]$l, 0); Rapport 'Molette (lignes par cran)' $avant $l
  }
  '^imprimante$' {
    $p = Get-CimInstance Win32_Printer
    if (-not $Valeur -or $Valeur -eq 'liste') { $p | ForEach-Object { "{0} {1}" -f $(if ($_.Default) { '* ' } else { '  ' }), $_.Name }; break }
    $nom = if ($Valeur -eq 'defaut') { $Option } else { $Valeur }
    $cible = $p | Where-Object Name -match [regex]::Escape($nom) | Select-Object -First 1; if (-not $cible) { throw "Imprimante introuvable : $nom" }
    $avant = ($p | Where-Object Default).Name; (New-Object -ComObject WScript.Network).SetDefaultPrinter($cible.Name)
    Rapport 'Imprimante par défaut' $avant ((Get-CimInstance Win32_Printer | Where-Object Default).Name)
  }

  '^demarrage$' {
    $run = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'; $ok = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'
    $entrees = (Get-ItemProperty $run).PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' }
    $etat = { param($n) $b = Lire $ok $n; if ($b -and ($b[0] % 2) -eq 1) { 'désactivée' } else { 'activée' } }
    if (-not $Valeur -or $Valeur -eq 'liste') { $entrees | ForEach-Object { "{0,-12} {1}" -f (& $etat $_.Name), $_.Name }
        "(Applications installées pour tous les utilisateurs : nécessite admin, voir ouvrir 'démarrage')"; break }
    # 29/11/2026 (mesure finale) : oOTA passe action + valeur seulement (« demarrage "desactiver Steam" ») : le nom restait dans
    # $Valeur, $Option était vide, et un nom vide correspondait à la PREMIÈRE application de la liste. Le nom est séparé ici, et un nom
    # vide n'est jamais accepté.
    if (-not $Option -and $Valeur -match '^\s*((?:d[ée]s)?activ\w*|on|off|enl[eè]ve\w*|retire\w*)\s+(.+)$') { $Valeur = $Matches[1]; $Option = $Matches[2].Trim(' "''') }
    if ($Valeur -match '^(off|enl|retir)') { $Valeur = 'desactiver' } elseif ($Valeur -eq 'on') { $Valeur = 'activer' }
    # 29/11/2026 (soir, cas g45-g55) : « demarrage Discord » (le verbe perdu) était refusé ; un nom seul = on lit son état.
    if (-not $Option -and $Valeur -notmatch '^((d[ée]s)?activ|etat$)') { $Option = $Valeur.Trim(' "'''); $Valeur = 'etat' }
    if (-not $Option.Trim()) { throw "dis-moi quelle application (ex. demarrage `"desactiver Steam`"). Applications au démarrage : $(($entrees.Name) -join ', ')" }
    $cible = $entrees | Where-Object { $_.Name -match [regex]::Escape($Option) -or "$($_.Value)" -match [regex]::Escape($Option) } | Select-Object -First 1
    if (-not $cible) {
        $ailleurs = @('HKLM:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run') | ForEach-Object { (Get-ItemProperty $_ -ErrorAction SilentlyContinue).PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' -and ($_.Name -match [regex]::Escape($Option) -or "$($_.Value)" -match [regex]::Escape($Option)) } }
        if ($ailleurs) { "À FAIRE PAR L'UTILISATEUR : « $(@($ailleurs)[0].Name) » démarre pour tous les utilisateurs du PC : le changer demande les droits administrateur. Ouvre la page « Applications au démarrage » (ouvrir démarrage) et décoche-la. Dis-le-lui franchement (pas « c'est désactivé »)."; break }
        # 29/11/2026 (soir) : une application absente du démarrage ne se lance pas toute seule : pour « empêche X de se lancer »,
        # c'est la réponse (rien à changer), pas un échec qui envoyait Goose tourner en rond. Le dossier « Démarrage » est regardé aussi.
        $dossierDem = [Environment]::GetFolderPath('Startup')
        $raccourci = @(Get-ChildItem $dossierDem -File -ErrorAction SilentlyContinue | Where-Object { $_.BaseName -match [regex]::Escape($Option) }) | Select-Object -First 1
        if ($raccourci) { "À FAIRE PAR L'UTILISATEUR : « $($raccourci.BaseName) » démarre par un raccourci du dossier Démarrage ($dossierDem). Ouvre la page « Applications au démarrage » (ouvrir démarrage) et décoche-la."; break }
        if ($Valeur -match '^(d[ée]s|etat)') { "Rien à changer : « $Option » ne se lance pas au démarrage de Windows (applications au démarrage : $(($entrees.Name) -join ', '))."; break }
        throw "Application de démarrage introuvable : $Option (au démarrage : $(($entrees.Name) -join ', '))"
    }
    if ($Valeur -match '^etat') { "Démarrage de $($cible.Name) : $(& $etat $cible.Name)"; break }
    $avant = & $etat $cible.Name
    $octets = [byte[]](@($(if ($Valeur -match 'desact|désact') { 3 } else { 2 })) + @(0) * 11)
    Ecrire $ok $cible.Name $octets 'Binary'; Rapport "Démarrage de $($cible.Name)" $avant (& $etat $cible.Name)
  }

  # 29/11/2026 (A_AMELIORER : « mets l'écran en mode nuit » -> la page s'ouvrait seulement). Windows garde ce réglage dans un bloc
  # binaire du registre (format non documenté, connu de la communauté) : allumé = octet 18 à 0x15 et « 10 00 » inséré à l'octet 23 ;
  # éteint = 0x13 sans ces deux octets ; l'horodatage (octets 10 à 14, entier à longueur variable) doit avancer pour que Windows
  # applique le changement. Une copie du bloc est gardée avant ; un format inattendu n'est jamais modifié (on ouvre la page à la place).
  '^(eclairage-nocturne|mode-nuit|nightlight)$' {
    $k = if ($env:OOTA_CLE_ECLAIRAGE) { $env:OOTA_CLE_ECLAIRAGE } else { 'HKCU:\Software\Microsoft\Windows\CurrentVersion\CloudStore\Store\DefaultAccount\Current\default$windows.data.bluelightreduction.bluelightreductionstate\windows.data.bluelightreduction.bluelightreductionstate' }
    if (-not (Test-Path $k)) { throw "réglage introuvable : ouvre une fois la page (ouvrir `"éclairage nocturne`") pour que Windows le crée" }
    $etatE = { $b = [byte[]](Get-ItemProperty $k).Data; if ($b.Length -gt 25 -and $b[18] -eq 0x15 -and $b[23] -eq 0x10 -and $b[24] -eq 0x00) { 'activé' } elseif ($b.Length -gt 23 -and $b[18] -eq 0x13) { 'désactivé' } else { 'inconnu' } }
    $avant = & $etatE
    if (-not $Valeur -or $Valeur -eq 'etat') { "Éclairage nocturne : $avant"; break }
    $veut = OnOff $Valeur
    if ($avant -eq 'inconnu') { throw "format du réglage inattendu : je n'y touche pas. Utilise : ouvrir `"éclairage nocturne`"" }
    if ($veut -eq ($avant -eq 'activé')) { Rapport 'Éclairage nocturne' $avant $avant; break }
    $d = [byte[]](Get-ItemProperty $k).Data
    $sauve = Join-Path $env:LOCALAPPDATA 'oOTA\eclairage-nocturne-avant.bin'; New-Item -ItemType Directory -Force (Split-Path $sauve) | Out-Null; [IO.File]::WriteAllBytes($sauve, $d)
    $l = New-Object 'System.Collections.Generic.List[byte]'; $l.AddRange($d)
    if ($veut) { $l[18] = 0x15; $l.InsertRange(23, [byte[]](0x10, 0x00)) } else { $l[18] = 0x13; $l.RemoveRange(23, 2) }
    $t = [long][DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    for ($i = 0; $i -lt 5; $i++) { $o = $t -band 0x7F; $t = $t -shr 7; if ($i -lt 4) { $o = $o -bor 0x80 }; $l[10 + $i] = [byte]$o }
    Set-ItemProperty -Path $k -Name Data -Value ([byte[]]$l.ToArray()) -Type Binary
    Start-Sleep -Milliseconds 600
    Rapport 'Éclairage nocturne' $avant (& $etatE)
  }

  '^fuseau$' {
    if (-not $Valeur -or $Valeur -eq 'liste') { Get-TimeZone -ListAvailable | Where-Object { -not $Option -or $_.Id -match $Option -or $_.DisplayName -match $Option } | ForEach-Object { "$($_.Id)  |  $($_.DisplayName)" }; break }
    $avant = (Get-TimeZone).Id; Set-TimeZone -Id $Valeur; Rapport 'Fuseau horaire' $avant (Get-TimeZone).Id
  }
  '^format-regional$' { $avant = (Get-Culture).Name; Set-Culture $Valeur; Rapport 'Format régional (dates, nombres)' $avant $Valeur; "(Les applications déjà ouvertes doivent être relancées.)" }

  '^ouvrir$' {
    $page = $null
    foreach ($k in $pages.Keys) { if ($Valeur -match "(?i)($k)") { $page = $pages[$k]; break } }
    if (-not $page) { $page = ''; "Page non reconnue : ouverture de l'accueil des Paramètres." }
    explorer.exe "ms-settings:$page"; "OK : page Paramètres ouverte (ms-settings:$page)."
    # 23/11/2026 (test en vrai, n°218) : « mets l'écran en mode nuit » -> la page ouverte, puis Goose a écrit une clé de registre
    # inventée et a dit « activé ». Ce que cet outil ne sait pas régler lui-même, il le dit : c'est à l'utilisateur de cliquer.
    "À FAIRE PAR L'UTILISATEUR : le réglage lui-même se fait d'un clic dans cette page ; cet outil ne sait pas le changer seul. Dis-le-lui franchement (pas « c'est activé »)."
  }

  default {
    if ($bascules.Contains($Action.ToLower())) {
      $b = $bascules[$Action.ToLower()]; $t = if ($b.Type) { $b.Type } else { 'DWord' }
      $lire = { $v = Lire $b.C $b.N; if ("$v" -eq "$($b.On)") { 'activé' } elseif ($null -eq $v) { '(par défaut)' } else { 'désactivé' } }
      $avant = & $lire
      if (-not $Valeur -or $Valeur -eq 'etat') { "$Action : $avant"; break }
      try { Ecrire $b.C $b.N $(if (OnOff $Valeur) { $b.On } else { $b.Off }) $t }
      catch { throw "Windows bloque ce réglage sans droits admin ($($_.Exception.Message)). Utilise : ouvrir `"$Action`"" }
      if ($b.Z) { [NativeW]::Notifier($b.Z) }
      Rapport $Action $avant (& $lire)
      if ($b.Explorer) { "(Pour voir le changement : parametres.ps1 redemarrer-explorateur)" }
    } else { "Action inconnue : '$Action'."; Aide; exit 1 }
  }
}
} catch { Write-Output "ÉCHEC : $($_.Exception.Message)"; exit 1 }
